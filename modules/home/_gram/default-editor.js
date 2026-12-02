const bridge = globalThis.ObjC;
const cocoa = globalThis.$;
bridge.import("AppKit");
bridge.import("CoreServices");

const gram = "app.liten.Gram";
const allRoles = 0xffffffff;
// Use specific types so Xcode keeps its projects, workspaces and other IDE documents.
const types = [
    "public.plain-text",
    "public.json",
    "public.geojson",
    "public.yaml",
    "public.xml",
    "com.apple.property-list",
    "com.apple.xml-property-list",
    "com.apple.dt.document.ascii-property-list",
    "public.swift-source",
    "public.c-source",
    "public.c-header",
    "public.c-plus-plus-source",
    "public.c-plus-plus-header",
    "public.objective-c-source",
    "public.objective-c-plus-plus-source",
    "public.module-map",
    "public.opencl-source",
    "public.assembly-source",
    "public.nasm-assembly-source",
    "public.mig-source",
    "com.apple.metal",
    "com.apple.rez-source",
    "com.apple.text-based-dylib",
    "org.khronos.glsl-source",
    "org.khronos.glsl.vertex-shader",
    "org.khronos.glsl.fragment-shader",
    "org.khronos.glsl.geometry-shader",
    "org.khronos.glsl.tess-control-shader",
    "org.khronos.glsl.tess-evaluation-shader",
    "public.bash-script",
    "public.csh-script",
    "public.ksh-script",
    "public.tcsh-script",
    "public.zsh-script",
    "public.python-script",
    "public.ruby-script",
    "public.php-script",
    "com.apple.scripting-definition",
    "com.apple.xcode.apinotes",
    "com.apple.xcode.configsettings",
    "com.apple.xcode.strings-text",
    "com.apple.xcode.strings-dictionary",
    "com.topografix.gpx",
];

function setDefaults() {
    if (cocoa.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier(gram).isNil()) {
        throw new Error("Gram is not registered with Launch Services");
    }
    // Finder can use an installed app's type declaration or a dynamic UTI
    // for these extensions, so resolve them on this Mac.
    const extensionTypes = ["md", "markdown", "jsonc", "nix", "toml"].map(extension => {
        const type = cocoa.UTTypeCreatePreferredIdentifierForTag(
            cocoa.kUTTagClassFilenameExtension, cocoa(extension), cocoa.kUTTypeData
        );
        return bridge.unwrap(bridge.castRefToObject(type));
    });
    const failures = [];
    for (const type of new Set(types.concat(extensionTypes))) {
        const status = cocoa.LSSetDefaultRoleHandlerForContentType(cocoa(type), allRoles, cocoa(gram));
        if (status !== 0) failures.push(`${type}: ${status}`);
    }
    if (failures.length) throw new Error(`Could not set Gram as default: ${failures.join(", ")}`);
}

setDefaults();
