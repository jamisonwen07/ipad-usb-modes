// Small synchronous ABI used only by the serial Swift helper, never by the GUI.
mod image;
use idevice::{
    IdeviceService, ReadWrite, RsdService,
    core_device::{
        AppServiceClient, ImageFormat, ScreenCaptureServiceClient,
        hid::{
            ButtonState, IndigoHidClient, TOUCHSCREEN_STATE_CONTACT, TOUCHSCREEN_STATE_RELEASE,
            UniversalHidServiceClient,
        },
    },
    core_device_proxy::CoreDeviceProxy,
    lockdown::LockdownClient,
    mobile_image_mounter::ImageMounter,
    provider::{IdeviceProvider, UsbmuxdProvider},
    rsd::RsdHandshake,
    springboardservices::SpringBoardServicesClient,
    tcp::handle::AdapterHandle,
    usbmuxd::{Connection, UsbmuxdAddr, UsbmuxdConnection},
};
use std::{
    cell::RefCell,
    ffi::{CStr, c_char},
    future::Future,
    time::Duration,
};
use tokio::{
    runtime::{Builder, Runtime},
    time::{sleep, timeout},
};

type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;
type Wire = Box<dyn ReadWrite>;
struct Input {
    touch: UniversalHidServiceClient<Wire>,
    keys: Option<IndigoHidClient<Wire>>,
    adapter: AdapterHandle,
    rsd: RsdHandshake,
    orientation: SpringBoardServicesClient,
}
struct Frames {
    service: ScreenCaptureServiceClient<Wire>,
    _adapter: AdapterHandle,
    _rsd: RsdHandshake,
}
struct Device {
    wireless: bool,
    frames: Option<Frames>,
    provider: UsbmuxdProvider,
    lock: LockdownClient,
    input: Option<Input>,
}

fn normalized(id: &str) -> String {
    id.replace('-', "").to_ascii_lowercase()
}

fn select<'a>(
    list: &'a [idevice::usbmuxd::UsbmuxdDevice],
    id: &str,
    wireless: bool,
) -> Option<&'a idevice::usbmuxd::UsbmuxdDevice> {
    let mut usb = list.iter().filter(|d| d.connection_type == Connection::Usb);
    if !wireless {
        let d = usb.next()?;
        return (usb.next().is_none() && normalized(&d.udid) == id).then_some(d);
    }
    if usb.any(|d| normalized(&d.udid) == id) {
        return None;
    }
    let mut matched = list.iter().filter(|d| {
        matches!(d.connection_type, Connection::Network(_)) && normalized(&d.udid) == id
    });
    let d = matched.next()?;
    matched.next().is_none().then_some(d)
}

async fn registered(id: &str, wireless: bool) -> Result<UsbmuxdProvider> {
    let list = UsbmuxdConnection::default().await?.get_devices().await?;
    let d = select(&list, id, wireless).ok_or("missing or ambiguous target")?;
    Ok(d.to_provider(UsbmuxdAddr::default(), "iPad USB Modes"))
}

impl Device {
    async fn bind(id: &str, wireless: bool) -> Result<Self> {
        let provider = registered(id, wireless).await?;
        let mut lock = LockdownClient::connect(&provider).await?;
        lock.start_session(&provider.get_pairing_file().await?)
            .await?;
        if lock.get_value(Some("DeviceClass"), None).await?.as_string() != Some("iPad") {
            return Err("wrong class".into());
        }
        let actual = lock.get_value(Some("UniqueDeviceID"), None).await?;
        if normalized(actual.as_string().ok_or("missing device id")?) != id {
            return Err("device mismatch".into());
        }
        Ok(Self {
            wireless,
            frames: None,
            provider,
            lock,
            input: None,
        })
    }

    async fn locked(&mut self) -> Result<bool> {
        let actual = registered(&normalized(&self.provider.udid), self.wireless).await?;
        if actual.device_id != self.provider.device_id {
            return Err("reconnected".into());
        }
        self.lock
            .get_value(Some("PasswordProtected"), None)
            .await?
            .as_boolean()
            .ok_or("lock".into())
    }

    async fn unlocked(&mut self) -> Result<()> {
        if self.locked().await? {
            return Err("locked".into());
        }
        Ok(())
    }

    async fn tunnel(&mut self) -> Result<(AdapterHandle, RsdHandshake)> {
        self.unlocked().await?;
        let proxy = CoreDeviceProxy::connect(&self.provider).await?;
        let port = proxy.tunnel_info().server_rsd_port;
        let mut adapter = proxy.create_software_tunnel()?.to_async_handle();
        let rsd = RsdHandshake::new(adapter.connect(port).await?).await?;
        Ok((adapter, rsd))
    }

    async fn input(&mut self) -> Result<i32> {
        let (mut adapter, mut rsd) = self.tunnel().await?;
        let mut touch = UniversalHidServiceClient::connect_rsd(&mut adapter, &mut rsd).await?;
        let screens = touch
            .list_connected_services()
            .await?
            .into_iter()
            .filter(|s| s.primary_usage_page == Some(13) && s.primary_usage == Some(4))
            .count();
        if screens != 1 {
            return Err("touchscreen".into());
        }
        let mut orientation = SpringBoardServicesClient::connect(&self.provider).await?;
        orientation.get_interface_orientation().await?;
        self.unlocked().await?;
        self.input = Some(Input {
            touch,
            keys: None,
            adapter,
            rsd,
            orientation,
        });
        Ok(1)
    }
    async fn launch(&mut self) -> Result<i32> {
        let (mut adapter, mut rsd) = self.tunnel().await?;
        let mut apps = AppServiceClient::connect_rsd(&mut adapter, &mut rsd).await?;
        self.unlocked().await?;
        apps.launch_application(
            "com.peetzweg.opensidecar.ios",
            &[],
            false,
            false,
            None,
            None,
            None,
        )
        .await?;
        Ok(1)
    }
    fn channel(&mut self) -> Result<&mut Input> {
        self.input.as_mut().ok_or("no input".into())
    }
}

thread_local! {
    static DEVICE: RefCell<Option<Device>> = const { RefCell::new(None) };
    static RT: Runtime = Builder::new_multi_thread().worker_threads(2).enable_all().build().expect("runtime");
}
fn call(ms: u64, future: impl Future<Output = Result<i32>>) -> i32 {
    RT.with(|rt| {
        rt.block_on(async {
            timeout(Duration::from_millis(ms), future)
                .await
                .ok()
                .and_then(|r| r.ok())
                .unwrap_or(-1)
        })
    })
}
// No concurrent calls or callbacks into this interface. Move the session out of
// the cell so no borrow can cross an asynchronous suspension.
fn device(ms: u64, op: impl AsyncFnOnce(&mut Device) -> Result<i32>) -> i32 {
    DEVICE.with(|slot| {
        let Some(mut d) = slot.take() else { return -1 };
        let result = call(ms, op(&mut d));
        slot.replace(Some(d));
        result
    })
}

/// SAFETY: Swift supplies a NUL-terminated identifier valid throughout this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn usb_bind(id: *const c_char, wireless: i32) -> i32 {
    if id.is_null() {
        return -1;
    }
    let Ok(s) = unsafe { CStr::from_ptr(id) }.to_str() else {
        return -1;
    };
    let id = normalized(s);
    if !(22..=40).contains(&id.len()) || !id.bytes().all(|c| c.is_ascii_hexdigit()) {
        return -1;
    }
    call(5500, async {
        let dev = Device::bind(&id, wireless != 0).await?;
        DEVICE.with(|slot| slot.replace(Some(dev)));
        Ok(1)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn usb_lock() -> i32 {
    device(1600, async |d| Ok(i32::from(d.locked().await?)))
}

#[unsafe(no_mangle)]
pub extern "C" fn usb_check_image() -> i32 {
    device(4000, async |d| {
        d.unlocked().await?;
        let mut m = ImageMounter::connect(&d.provider).await?;
        if !m.query_developer_mode_status().await? {
            return Ok(3);
        }
        match m.lookup_image("Personalized").await {
            Ok(id) if !id.is_empty() => Ok(1),
            Err(idevice::IdeviceError::NotFound) => Ok(2),
            _ => Err("unknown mount state".into()),
        }
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn usb_input() -> i32 {
    device(8000, async |d| d.input().await)
}
#[unsafe(no_mangle)]
pub extern "C" fn usb_open_receiver() -> i32 {
    device(12000, async |d| d.launch().await)
}
#[unsafe(no_mangle)]
pub extern "C" fn usb_orientation() -> i32 {
    device(850, async |d| {
        Ok(d.channel()?.orientation.get_interface_orientation().await? as i32)
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn usb_touch(x: u16, y: u16, pressed: i32) -> i32 {
    device(450, async |d| {
        let state = if pressed != 0 {
            TOUCHSCREEN_STATE_CONTACT
        } else {
            TOUCHSCREEN_STATE_RELEASE
        };
        d.channel()?
            .touch
            .send_touchscreen(state, x, y, None)
            .await?;
        Ok(1)
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn usb_key(usage: u16) -> i32 {
    if !matches!(usage, 4..=39 | 44) {
        return -1;
    }
    dispatch_button(Some(usage))
}

#[unsafe(no_mangle)]
pub extern "C" fn usb_home() -> i32 {
    dispatch_button(None)
}

// Only Home and the allowlisted unmodified character keys are exposed.
async fn button(
    keys: &mut IndigoHidClient<Wire>,
    usage: Option<u16>,
    state: ButtonState,
) -> Result<()> {
    match usage {
        Some(key) => keys.send_keyboard(key.into(), state).await?,
        None => keys.send_button(0x0c, 0x40, state).await?,
    }
    Ok(())
}

fn dispatch_button(usage: Option<u16>) -> i32 {
    device(520, async |d| {
        let c = d.channel()?;
        if c.keys.is_none() {
            c.keys = Some(IndigoHidClient::connect_rsd(&mut c.adapter, &mut c.rsd).await?);
        }
        let keys = c.keys.as_mut().ok_or("keyboard")?;
        button(keys, usage, ButtonState::Down).await?;
        sleep(Duration::from_millis(if usage.is_some() { 12 } else { 80 })).await;
        if let Err(e) = button(keys, usage, ButtonState::Up).await {
            let _ = button(keys, usage, ButtonState::Up).await;
            return Err(e);
        }
        Ok(1)
    })
}

// Reveal the switch only. The user enables it and confirms on the device.
#[unsafe(no_mangle)]
pub extern "C" fn usb_reveal_developer_setting() -> i32 {
    device(4000, async |d| {
        d.unlocked().await?;
        idevice::amfi::AmfiClient::connect(&d.provider)
            .await?
            .reveal_developer_mode_option_in_ui()
            .await?;
        Ok(1)
    })
}

// Enable Finder visibility only after confirmation over a trusted USB session.
// Leave sync, debugging, and the user's other Finder preferences alone.
#[unsafe(no_mangle)]
pub extern "C" fn usb_enable_wifi() -> i32 {
    device(5000, async |d| {
        if d.wireless {
            return Err("USB required".into());
        }
        d.unlocked().await?;
        let domain = Some("com.apple.mobile.wireless_lockdown");
        let key = "EnableWifiConnections";
        if d.lock
            .get_value(Some(key), domain)
            .await
            .ok()
            .and_then(|v| v.as_boolean())
            != Some(true)
        {
            d.lock.set_value(key, true.into(), domain).await?;
        }
        if d.lock.get_value(Some(key), domain).await?.as_boolean() != Some(true) {
            return Err("Wi-Fi not enabled".into());
        }
        Ok(1)
    })
}

/// SAFETY: the Swift reader owns a writable buffer of capacity bytes during this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn usb_next_frame(output: *mut u8, capacity: usize) -> i32 {
    if output.is_null() {
        return -1;
    }
    device(9500, async |d| {
        // The bound provider selects USB or Wi-Fi. Revalidate that exact
        // transport and pairing on both sides of every screenshot.
        if d.frames.is_none() {
            let (mut adapter, mut rsd) = d.tunnel().await?;
            let service = ScreenCaptureServiceClient::connect_rsd(&mut adapter, &mut rsd).await?;
            d.frames = Some(Frames {
                service,
                _adapter: adapter,
                _rsd: rsd,
            });
        }
        d.unlocked().await?;
        let data = d
            .frames
            .as_mut()
            .ok_or("no service")?
            .service
            .take_screenshot(None, ImageFormat::Png)
            .await?;
        d.unlocked().await?;
        if data.is_empty() || data.len() > capacity || data.len() > i32::MAX as usize {
            return Err("frame size".into());
        }
        unsafe { std::ptr::copy_nonoverlapping(data.as_ptr(), output, data.len()) }
        Ok(data.len() as i32)
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn priority_and_identity() {
        use idevice::usbmuxd::UsbmuxdDevice;
        let net = UsbmuxdDevice {
            udid: "aa-bb".into(),
            device_id: 1,
            connection_type: Connection::Network("127.0.0.1".parse().unwrap()),
        };
        let usb = UsbmuxdDevice {
            connection_type: Connection::Usb,
            device_id: 2,
            ..net.clone()
        };
        let both = [net.clone(), usb.clone()];
        assert!(select(&both, "aabb", true).is_none());
        assert_eq!(select(&both, "aabb", false).unwrap().device_id, 2);
        assert!(select(&both[..1], "aabb", true).is_some());
        assert!(select(&both[..1], "aabb", false).is_none());
        assert!(select(&both[..1], "ffff", true).is_none());
        assert!(select(&[net.clone(), net], "aabb", true).is_none());
        assert!(select(&[usb.clone(), usb], "aabb", false).is_none());
    }
    #[test]
    fn identifier_and_isolation() {
        assert_eq!(normalized("0000-AAff"), "0000aaff");
        assert_eq!(usb_touch(0, 0, 1), -1);
        assert_eq!(usb_open_receiver(), -1);
        assert_eq!(usb_key(0xe3), -1);
    }
}
