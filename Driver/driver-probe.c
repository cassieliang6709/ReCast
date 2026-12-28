// Loads a built HAL driver inside this process and prints the identity macOS
// would see. It never talks to coreaudiod, so no audio device is added.
//
// Usage: driver-probe <path to .driver>

#include <CoreAudio/AudioServerPlugIn.h>
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <stdlib.h>

static OSStatus HostPropertiesChanged(AudioServerPlugInHostRef host, AudioObjectID object,
                                      UInt32 count, const AudioObjectPropertyAddress *addresses) {
    return noErr;
}
static OSStatus HostCopyFromStorage(AudioServerPlugInHostRef host, CFStringRef key,
                                    CFPropertyListRef *data) {
    *data = NULL;
    return noErr;
}
static OSStatus HostWriteToStorage(AudioServerPlugInHostRef host, CFStringRef key,
                                   CFPropertyListRef data) {
    return noErr;
}
static OSStatus HostDeleteFromStorage(AudioServerPlugInHostRef host, CFStringRef key) {
    return noErr;
}
static OSStatus HostRequestConfigChange(AudioServerPlugInHostRef host, AudioObjectID device,
                                        UInt64 action, void *info) {
    return noErr;
}

static const AudioServerPlugInHostInterface kHost = {
    HostPropertiesChanged, HostCopyFromStorage, HostWriteToStorage,
    HostDeleteFromStorage, HostRequestConfigChange,
};

static void Fail(const char *step) {
    fprintf(stderr, "driver-probe: %s failed\n", step);
    exit(1);
}

static AudioServerPlugInDriverRef LoadDriver(const char *path) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)path,
                                                           strlen(path), true);
    CFPlugInRef plugIn = CFPlugInCreate(NULL, url);
    if (!plugIn) Fail("opening the bundle");
    CFArrayRef factories =
        CFPlugInFindFactoriesForPlugInTypeInPlugIn(kAudioServerPlugInTypeUUID, plugIn);
    if (!factories || CFArrayGetCount(factories) != 1) Fail("finding exactly one factory");
    IUnknownVTbl **unknown = CFPlugInInstanceCreate(
        NULL, CFArrayGetValueAtIndex(factories, 0), kAudioServerPlugInTypeUUID);
    if (!unknown) Fail("creating the plug-in");
    AudioServerPlugInDriverRef driver = NULL;
    HRESULT result = (*unknown)->QueryInterface(
        unknown, CFUUIDGetUUIDBytes(kAudioServerPlugInDriverInterfaceUUID), (LPVOID *)&driver);
    if (result != S_OK || !driver) Fail("querying the driver interface");
    if ((*driver)->Initialize(driver, &kHost) != noErr) Fail("initializing the driver");
    return driver;
}

static void ReadProperty(AudioServerPlugInDriverRef driver, AudioObjectID object,
                         AudioObjectPropertySelector selector, UInt32 size, void *value) {
    AudioObjectPropertyAddress address = {selector, kAudioObjectPropertyScopeGlobal,
                                          kAudioObjectPropertyElementMain};
    UInt32 written = 0;
    OSStatus status = (*driver)->GetPropertyData(driver, object, getpid(), &address, 0, NULL,
                                                 size, &written, value);
    if (status != noErr || written != size) Fail("reading a property");
}

static void PrintString(AudioServerPlugInDriverRef driver, AudioObjectID object,
                        AudioObjectPropertySelector selector, const char *label) {
    CFStringRef value = NULL;
    char text[256];
    ReadProperty(driver, object, selector, sizeof(value), &value);
    if (!value || !CFStringGetCString(value, text, sizeof(text), kCFStringEncodingUTF8)) {
        Fail(label);
    }
    printf("%s=%s\n", label, text);
}

static void PrintTransport(AudioServerPlugInDriverRef driver, AudioObjectID object,
                           const char *label) {
    UInt32 value = 0;
    ReadProperty(driver, object, kAudioDevicePropertyTransportType, sizeof(value), &value);
    printf("%s=%c%c%c%c\n", label, value >> 24, value >> 16, value >> 8, value);
}

int main(int argc, char **argv) {
    if (argc != 2) Fail("reading the driver path argument");
    AudioServerPlugInDriverRef driver = LoadDriver(argv[1]);

    AudioObjectID box = 0;
    AudioObjectID device = 0;
    ReadProperty(driver, kAudioObjectPlugInObject, kAudioPlugInPropertyBoxList, sizeof(box), &box);
    ReadProperty(driver, kAudioObjectPlugInObject, kAudioPlugInPropertyDeviceList, sizeof(device),
                 &device);

    PrintString(driver, box, kAudioObjectPropertyName, "box.name");
    // BlackHole 0.6+ looks its own bundle up by ID here and crashes on a mismatch.
    PrintString(driver, box, kAudioObjectPropertyFirmwareVersion, "box.firmware");
    PrintTransport(driver, box, "box.transport");
    PrintString(driver, device, kAudioObjectPropertyName, "device.name");
    PrintString(driver, device, kAudioDevicePropertyDeviceUID, "device.uid");
    PrintString(driver, device, kAudioDevicePropertyModelUID, "device.model");
    PrintTransport(driver, device, "device.transport");
    return 0;
}
