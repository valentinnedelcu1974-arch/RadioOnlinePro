# Exercise the generated native registration patch without executing Flutter locally.
import pathlib, tempfile, subprocess, plistlib
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as temp:
 p=pathlib.Path(temp)
 (p/'ios/Runner').mkdir(parents=True);(p/'ios/Runner.xcodeproj').mkdir()
 (p/'native').mkdir();(p/'native/GlawPortrait.swift').write_text((root/'native/GlawPortrait.swift').read_text())
 with (p/'ios/Runner/Info.plist').open('wb') as f: plistlib.dump({},f)
 (p/'ios/Runner.xcodeproj/project.pbxproj').write_text('')
 (p/'ios/Runner/AppDelegate.swift').write_text('GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)')
 subprocess.run(['python3',str(root/'scripts/configure_ios.py')],cwd=p,check=True)
 text=(p/'ios/Runner/AppDelegate.swift').read_text()
 assert 'engineBridge.pluginRegistry.registrar(forPlugin: "GlawPortraitPlugin")' in text
 assert text.count('final class GlawPortraitPlugin')==1
 subprocess.run(['python3',str(root/'scripts/configure_ios.py')],cwd=p,check=True)
 assert (p/'ios/Runner/AppDelegate.swift').read_text().count('final class GlawPortraitPlugin')==1
 with (p/'ios/Runner/Info.plist').open('rb') as f: assert plistlib.load(f)['CFBundleDisplayName']=='Glaw Photo Creator X'
print('Native configuration registration and display name passed')
