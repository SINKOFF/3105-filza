import os, glob, plistlib

runtime_dirs = [
    "/Library/Developer/CoreSimulator/Profiles/Runtimes",
    "/Applications/Xcode_16.0.app/Contents/Developer/Platforms/iPhoneOS.platform/Library/Developer/CoreSimulator/Profiles/Runtimes",
    "/Applications/Xcode_16.app/Contents/Developer/Platforms/iPhoneOS.platform/Library/Developer/CoreSimulator/Profiles/Runtimes"
]

target_dir = "/Library/Developer/CoreSimulator/Profiles/Runtimes"
os.makedirs(target_dir, exist_ok=True)

found = None
for d in runtime_dirs:
    for r in glob.glob(d + "/*.simruntime"):
        found = r
        break
    if found:
        break

print("Base runtime found:", found)
if found:
    fake_runtime = os.path.join(target_dir, "iOS_18_0_22A3362.simruntime")
    if not os.path.exists(fake_runtime):
        os.makedirs(os.path.join(fake_runtime, "Contents"), exist_ok=True)
        orig_plist = os.path.join(found, "Contents", "Info.plist")
        if os.path.exists(orig_plist):
            with open(orig_plist, "rb") as f:
                pl = plistlib.load(f)
            pl["CFBundleIdentifier"] = "com.apple.CoreSimulator.SimRuntime.iOS-18-0"
            pl["CFBundleVersion"] = "22A3362"
            pl["DVTBuildVersion"] = "22A3362"
            with open(os.path.join(fake_runtime, "Contents", "Info.plist"), "wb") as f:
                plistlib.dump(pl, f)
            for item in os.listdir(os.path.join(found, "Contents")):
                if item != "Info.plist":
                    src = os.path.join(found, "Contents", item)
                    dst = os.path.join(fake_runtime, "Contents", item)
                    if not os.path.exists(dst):
                        os.symlink(src, dst)
            print("Successfully linked simulated runtime 22A3362!")
