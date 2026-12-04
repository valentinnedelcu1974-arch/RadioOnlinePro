from pathlib import Path
import plistlib,re
p=Path('ios/Runner/Info.plist')
with p.open('rb') as f: data=plistlib.load(f)
data.update(NSMotionUsageDescription='Measure rotation during experimental pivot capture.',NSMicrophoneUsageDescription='Record sound with your Glaw videos.',CFBundleDisplayName='Glaw Photo Creator X',NSCameraUsageDescription='Take a photo to edit in Glaw Photo Creator X.',NSPhotoLibraryUsageDescription='Choose a photo to edit in Glaw Photo Creator X.',NSPhotoLibraryAddUsageDescription='Save your exported photo to Photos.',ITSAppUsesNonExemptEncryption=False)
with p.open('wb') as f: plistlib.dump(data,f)
p=Path('ios/Runner.xcodeproj/project.pbxproj');s=p.read_text()
s=re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;', 'PRODUCT_BUNDLE_IDENTIFIER = com.radioonlinepro.player;',s)
s=re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;',s)
s=re.sub(r'TARGETED_DEVICE_FAMILY = [^;]+;', 'TARGETED_DEVICE_FAMILY = 1;',s);p.write_text(s)
p=Path('ios/Podfile')
if p.exists(): p.write_text(re.sub(r"^#?\s*platform :ios, '[^']+'", "platform :ios, '15.0'",p.read_text(),flags=re.M))
# The app itself uses preferences solely for onboarding and a local edit recipe.
p=Path('ios/Runner/PrivacyInfo.xcprivacy')
with p.open('wb') as f: plistlib.dump({'NSPrivacyTracking':False,'NSPrivacyTrackingDomains':[],
 'NSPrivacyCollectedDataTypes':[], 'NSPrivacyAccessedAPITypes':[{'NSPrivacyAccessedAPIType':'NSPrivacyAccessedAPICategoryUserDefaults','NSPrivacyAccessedAPITypeReasons':['CA92.1']}]},f)
# Register the app privacy manifest as an Xcode resource in generated projects.
p=Path('ios/Runner.xcodeproj/project.pbxproj');s=p.read_text()
if 'PrivacyInfo.xcprivacy' not in s:
 s=s.replace('/* Begin PBXBuildFile section */','/* Begin PBXBuildFile section */\n\t\tA43A43A43A43A43A43A43001 /* PrivacyInfo.xcprivacy in Resources */ = {isa = PBXBuildFile; fileRef = A43A43A43A43A43A43A43002 /* PrivacyInfo.xcprivacy */; };')
 s=s.replace('/* Begin PBXFileReference section */','/* Begin PBXFileReference section */\n\t\tA43A43A43A43A43A43A43002 /* PrivacyInfo.xcprivacy */ = {isa = PBXFileReference; lastKnownFileType = text.xml; path = PrivacyInfo.xcprivacy; sourceTree = "<group>"; };')
 s=s.replace('/* Runner */ = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (','/* Runner */ = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\tA43A43A43A43A43A43A43002 /* PrivacyInfo.xcprivacy */,')
 s=re.sub(r'(isa = PBXResourcesBuildPhase;\n\s*buildActionMask = [^;]+;\n\s*files = \()',r'\1\n\t\t\t\tA43A43A43A43A43A43A43001 /* PrivacyInfo.xcprivacy in Resources */,',s,count=1)
 p.write_text(s)
# Keep native Vision integration in AppDelegate's compiled file, avoiding generated-project drift.
p=Path('ios/Runner/AppDelegate.swift');s=p.read_text()
if 'GlawPortraitPlugin.register' not in s:
 for registry in ['engineBridge.pluginRegistry', 'self']:
  needle=f'GeneratedPluginRegistrant.register(with: {registry})'
  if needle in s:
   s=s.replace(needle,needle+f'\n    if let registrar = {registry}.registrar(forPlugin: "GlawPortraitPlugin") {{ GlawPortraitPlugin.register(with: registrar) }}')
 if 'GlawPortraitPlugin.register' not in s: raise RuntimeError('Unsupported Flutter AppDelegate template')
 s+='\n'+Path('native/GlawPortrait.swift').read_text()
 p.write_text(s)
