// Personalization using idevice's public request builder. The upstream send()
// method uses HTTP. Serialize only the DDI fields and use the system HTTPS
// transport with redirects disabled instead. Never log or persist the ticket.
use super::{Device, ImageMounter, Result, device};
use idevice::{
    IdeviceError, IdeviceService,
    tss::{TSSRequest, extract_img4_ticket, select_build_identity},
};
use plist::{Dictionary, Value};
use sha2::{Digest, Sha256, Sha384};

type Sign = extern "C" fn(*const u8, usize, *mut u8, usize) -> usize;
const MAX_REPLY: usize = 1024 * 1024;
fn number(d: &Dictionary, k: &str) -> Result<u64> {
    d.get(k)
        .and_then(Value::as_unsigned_integer)
        .ok_or("identity".into())
}

fn request(manifest: &Dictionary, ids: &Dictionary, nonce: Vec<u8>, ecid: u64) -> Result<Vec<u8>> {
    let (board, chip) = (number(ids, "BoardId")?, number(ids, "ChipID")?);
    let build = select_build_identity(manifest, board, chip, None)?;
    let parts = build
        .get("Manifest")
        .and_then(Value::as_dictionary)
        .ok_or("parts")?;
    let rules = parts
        .get("LoadableTrustCache")
        .and_then(Value::as_dictionary)
        .and_then(|d| d.get("Info"))
        .and_then(Value::as_dictionary)
        .and_then(|d| d.get("RestoreRequestRules"))
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or_default();
    let mut tss = TSSRequest::new();
    tss.add_ap_personalization_identifiers(ids);
    tss.set_ap_img4_ticket(true);
    tss.set_bb_ticket(true);
    if nonce.is_empty() {
        return Err("nonce".into());
    }
    tss.add_common_tags(board, chip, ecid, Some(nonce), Some(vec![0; 20]));
    let mut params = Dictionary::new();
    for name in ["ApProductionMode", "ApSecurityMode", "ApSupportsImg4"] {
        params.insert(name.into(), Value::Boolean(true));
    }
    tss.populate_from_manifest(build, &params, Some(rules))?;
    let mut body = Dictionary::new();
    for name in [
        "@HostPlatformInfo",
        "@VersionInfo",
        "@UUID",
        "@ApImg4Ticket",
        "@BBTicket",
        "ApBoardID",
        "ApChipID",
        "ApECID",
        "ApProductionMode",
        "ApSecurityDomain",
        "ApSecurityMode",
        "UID_MODE",
        "ApNonce",
        "SepNonce",
        "PersonalizedDMG",
        "LoadableTrustCache",
    ] {
        body.insert(
            name.into(),
            tss.remove(name).ok_or("incomplete DDI request")?,
        );
    }
    for key in ids.keys().filter(|k| k.starts_with("Ap,")) {
        if let Some(v) = tss.remove(key) {
            body.insert(key.clone(), v);
        }
    }
    let mut bytes = Vec::new();
    plist::to_writer_xml(&mut bytes, &body)?;
    Ok(bytes)
}

fn response(bytes: &[u8]) -> Result<Vec<u8>> {
    let raw = bytes
        .strip_prefix(b"STATUS=0&MESSAGE=SUCCESS&REQUEST_STRING=")
        .ok_or("TSS rejected")?;
    let dict: Dictionary = plist::from_bytes(raw)?;
    let ticket = extract_img4_ticket(&dict)?;
    if ticket.len() < 300 || !ticket.windows(4).any(|s| s == b"IM4M") {
        return Err("ticket".into());
    }
    Ok(ticket)
}

async fn present(d: &Device) -> Result<Option<Vec<u8>>> {
    let mut m = ImageMounter::connect(&d.provider).await?;
    match m.lookup_image("Personalized").await {
        Ok(id) => Ok(Some(id)),
        Err(IdeviceError::NotFound) => Ok(None),
        Err(e) => Err(e.into()),
    }
}

async fn prepare(
    d: &mut Device,
    manifest: &[u8],
    image: &[u8],
    trust: &[u8],
    post: Sign,
) -> Result<i32> {
    d.unlocked().await?;
    if present(d).await?.is_some() {
        return Ok(1);
    }
    let build: Dictionary = plist::from_bytes(manifest)?;
    let hash = Sha384::digest(image).to_vec();
    let cached = ImageMounter::connect(&d.provider)
        .await?
        .query_personalization_manifest("DeveloperDiskImage", hash.clone())
        .await;
    let ticket = match cached {
        Ok(data) if !data.is_empty() => data,
        Err(
            IdeviceError::NotFound
            | IdeviceError::InternalError(_)
            | IdeviceError::UnknownErrorType(_),
        ) => {
            // An unsuccessful lookup closes the mobile image mounter socket.
            d.unlocked().await?;
            let ecid = d
                .lock
                .get_value(Some("UniqueChipID"), None)
                .await?
                .as_unsigned_integer()
                .ok_or("ECID")?;
            let mut m = ImageMounter::connect(&d.provider).await?;
            let ids = m.query_personalization_identifiers(None).await?;
            let nonce = m.query_nonce(Some("DeveloperDiskImage")).await?;
            drop(m);
            let body = request(&build, &ids, nonce, ecid)?;
            let mut reply = vec![0; MAX_REPLY];
            let size = post(body.as_ptr(), body.len(), reply.as_mut_ptr(), reply.len());
            response(reply.get(..size).ok_or("size")?)?
        }
        _ => return Err("cache lookup".into()),
    };
    d.unlocked().await?;
    if present(d).await?.is_some() {
        return Ok(1);
    }
    let mut m = ImageMounter::connect(&d.provider).await?;
    m.upload_image("Personalized", image, ticket.clone())
        .await?;
    d.unlocked().await?;
    m.mount_image("Personalized", ticket, Some(trust.to_vec()), None)
        .await?;
    drop(m);
    if present(d).await? != Some(hash) {
        return Err("mounted image".into());
    }
    Ok(1)
}

// Files are pinned independently of the download location and local cache.
pub const PINS: [&str; 3] = [
    "9fee1f773fae2c81f313d4e04872a756d4cce2896354d6321e6d66fbb9b91816",
    "90e3ceb3dfb331f1336a8825a033057ca9472ed7a327bb9aedf86caf734bc51e",
    "9a37d231c13a26745a40d5f786c57dc6b7ea9de4243fd196aba02cbd576370f5",
];
fn verified(data: &[u8], pin: &str) -> bool {
    format!("{:x}", Sha256::digest(data)) == pin
}

/// # Safety
/// The helper owns all three non-null byte buffers until the synchronous
/// call returns. Its callback writes no more than the supplied capacity.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn usb_prepare(
    m: *const u8,
    ml: usize,
    i: *const u8,
    il: usize,
    t: *const u8,
    tl: usize,
    post: Sign,
) -> i32 {
    if m.is_null()
        || i.is_null()
        || t.is_null()
        || ml > 4_000_000
        || il > 40_000_000
        || tl > 1_000_000
    {
        return -1;
    }
    let (manifest, image, trust) = unsafe {
        (
            std::slice::from_raw_parts(m, ml),
            std::slice::from_raw_parts(i, il),
            std::slice::from_raw_parts(t, tl),
        )
    };
    if ![manifest, image, trust]
        .into_iter()
        .zip(PINS)
        .all(|(data, pin)| verified(data, pin))
    {
        return -1;
    }
    device(65_000, async |d| {
        prepare(d, manifest, image, trust, post).await
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn rejects_wrong_data() {
        for pin in PINS {
            assert!(!verified(b"not an image", pin));
        }
        for s in [
            "STATUS=94&MESSAGE=FAIL",
            "STATUS=0&MESSAGE=SUCCESS&REQUEST_STRING=invalid",
            "",
        ] {
            assert!(response(s.as_bytes()).is_err());
        }
    }
    #[test]
    fn rejects_wrong_device() {
        assert!(request(&Dictionary::new(), &Dictionary::new(), vec![1], 1).is_err())
    }
}

/// # Safety
/// Swift guarantees a valid buffer of the stated length for this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn usb_valid_file(index: i32, bytes: *const u8, size: usize) -> i32 {
    if bytes.is_null() || size > 40_000_000 {
        return 0;
    }
    let Some(pin) = PINS.get(index as usize) else {
        return 0;
    };
    i32::from(verified(
        unsafe { std::slice::from_raw_parts(bytes, size) },
        pin,
    ))
}
