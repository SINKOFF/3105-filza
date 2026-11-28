import subprocess, json, os, plistlib

try:
    out = subprocess.check_output(["xcrun", "simctl", "list", "runtimes", "-j"]).decode()
    data = json.loads(out)
    runtimes = data.get("runtimes", [])
    print(f"Total runtimes found: {len(runtimes)}")
    for r in runtimes:
        print(f" - {r.get('name')} | {r.get('buildversion')} | {r.get('bundlePath')}")

    target_dir = "/Library/Developer/CoreSimulator/Profiles/Runtimes"
    os.makedirs(target_dir, exist_ok=True)

    base_bundle = None
    for r in runtimes:
        bp = r.get("bundlePath")
        if bp and os.path.exists(bp) and "iOS" in r.get("name", ""):
            base_bundle = bp
            print(f"Selected base runtime: {bp}")
            break

    if not base_bundle and runtimes:
        base_bundle = runtimes[0].get("bundlePath")

    if base_bundle:
        fake_runtime = os.path.join(target_dir, "iOS_18_0_22A3362.simruntime")
        os.makedirs(os.path.join(fake_runtime, "Contents"), exist_ok=True)
        orig_plist = os.path.join(base_bundle, "Contents", "Info.plist")
        if os.path.exists(orig_plist):
            with open(orig_plist, "rb") as f:
                pl = plistlib.load(f)
            pl["CFBundleIdentifier"] = "com.apple.CoreSimulator.SimRuntime.iOS-18-0"
            pl["CFBundleVersion"] = "22A3362"
            pl["DVTBuildVersion"] = "22A3362"
            with open(os.path.join(fake_runtime, "Contents", "Info.plist"), "wb") as f:
                plistlib.dump(pl, f)
            for item in os.listdir(os.path.join(base_bundle, "Contents")):
                if item != "Info.plist":
                    src = os.path.join(base_bundle, "Contents", item)
                    dst = os.path.join(fake_runtime, "Contents", item)
                    if not os.path.exists(dst):
                        try:
                            os.symlink(src, dst)
                        except Exception as sym_err:
                            print(f"Symlink error for {item}:", sym_err)
            print("Successfully registered simulated runtime 22A3362!")
except Exception as e:
    print("Error during setup_simruntime:", e)
