import re, pathlib, sys

p = pathlib.Path('android/app/build.gradle')
if not p.exists():
    print('android/app/build.gradle not found'); sys.exit(1)
s = p.read_text()

DESUGAR = "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:1.2.2'"

if 'coreLibraryDesugaringEnabled' not in s:
    s = re.sub(r'(compileOptions\s*\{)', r'\1\n        coreLibraryDesugaringEnabled true', s, count=1)
    if re.search(r'^dependencies\s*\{', s, re.M):
        s = re.sub(r'^(dependencies\s*\{)', r'\1\n    ' + DESUGAR, s, count=1, flags=re.M)
    else:
        s += '\ndependencies {\n    ' + DESUGAR + '\n}\n'

if 'tracker.keystore' not in s:
    block = (
        "    signingConfigs {\n"
        "        release {\n"
        "            storeFile file(\"tracker.keystore\")\n"
        "            storePassword \"tracker123\"\n"
        "            keyAlias \"tracker\"\n"
        "            keyPassword \"tracker123\"\n"
        "        }\n"
        "    }\n\n"
    )
    s = re.sub(r'(\n\s*buildTypes\s*\{)', '\n' + block + r'\1', s, count=1)
    s = re.sub(r'signingConfigs\.debug', 'signingConfigs.release', s)

p.write_text(s)
print(s)
