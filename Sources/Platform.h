#include <IOKit/IOMessage.h>
#include <IOKit/pwr_mgt/IOPM.h>
#include <libproc.h>
#include <sys/proc_info.h>

enum { processPathBufferSize = PROC_PIDPATHINFO_MAXSIZE };

static inline uint32_t clamshellStateMessage(void) {
    return kIOPMMessageClamshellStateChange;
}

static inline uint32_t systemCanSleepMessage(void) {
    return kIOMessageCanSystemSleep;
}

static inline uint32_t systemWillSleepMessage(void) {
    return kIOMessageSystemWillSleep;
}
