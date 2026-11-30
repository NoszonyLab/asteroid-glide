//! Time that goes on while the watch sleeps, which `Instant` does not.

use std::{mem::MaybeUninit, time::Duration};

/// Since the boot, sleep included.
pub fn now() -> Duration {
    let mut time = MaybeUninit::<libc::timespec>::zeroed();
    // SAFETY: the pointer is valid, and all zeroes is a valid `timespec`
    // should the call fail.
    let time = unsafe {
        libc::clock_gettime(libc::CLOCK_BOOTTIME, time.as_mut_ptr());
        time.assume_init()
    };
    Duration::new(time.tv_sec as u64, time.tv_nsec as u32)
}
