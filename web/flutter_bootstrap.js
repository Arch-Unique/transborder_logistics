{{flutter_js}}
{{flutter_build_config}}

// Each deploy puts its files in a folder of their own (filled in here by
// tool/version_web_build.sh), because Flutter gives every build the same file
// names and browsers go on using the copy they saved earlier.
const build = "";
_flutter.loader.load(
  build ? { config: { entrypointBaseUrl: build, assetBase: build } } : undefined,
);
