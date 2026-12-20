# Build an isolated simulator-only UI test target. Nothing from Demo is linked into the IPA.
import plistlib, pathlib
root=pathlib.Path("NPS.xcodeproj")
file=root/"project.pbxproj"
p=plistlib.loads(file.read_bytes())
def k(n): return '%024X'%n
o=p['objects']
def add(n,kind,**props):
    o[k(n)]=dict(isa=kind,**props)
    return k(n)
source=add(202,'PBXFileReference',path='Demo/Tour.swift',lastKnownFileType='sourcecode.swift',sourceTree='<group>')
o[k(3)]['children'].append(source)
product=add(203,'PBXFileReference',path='Tour.xctest',explicitFileType='wrapper.cfbundle',sourceTree='BUILT_PRODUCTS')
o[k(4)]['children'].append(product)
phase=add(204,'PBXSourcesBuildPhase',files=[add(205,'PBXBuildFile',fileRef=source)],buildActionMask=2147483647,runOnlyForDeploymentPostprocessing=0)
proxy=add(206,'PBXContainerItemProxy',containerPortal=k(1),proxyType=1,remoteGlobalIDString=k(2),remoteInfo='NPS')
dep=add(207,'PBXTargetDependency',target=k(2),targetProxy=proxy)
settings=dict(PRODUCT_NAME='Tour',PRODUCT_BUNDLE_IDENTIFIER='com.haker112233.nps.tour',TEST_TARGET_NAME='NPS',TARGETED_DEVICE_FAMILY='1',GENERATE_INFOPLIST_FILE='YES',CODE_SIGN_STYLE='Automatic',SWIFT_VERSION='5.0')
configs=[add(210+i,'XCBuildConfiguration',name=name,buildSettings=settings) for i,name in enumerate(['Debug','Release'])]
cl=add(212,'XCConfigurationList',buildConfigurations=configs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
ui=add(201,'PBXNativeTarget',name='Tour',productName='Tour',productReference=product,buildConfigurationList=cl,buildPhases=[phase],buildRules=[],dependencies=[dep],productType='com.apple.product-type.bundle.ui-testing')
o[k(1)]['targets'].append(ui)
o[k(1)]['attributes']=dict(TargetAttributes={ui:dict(TestTargetID=k(2))})
file.write_bytes(plistlib.dumps(p))
schemes=root/'xcshareddata'/'xcschemes'
schemes.mkdir(parents=True,exist_ok=True)
def ref(id,name,ext):
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{k(id)}" BuildableName="{name}.{ext}" BlueprintName="{name}" ReferencedContainer="container:NPS.xcodeproj"/>'
app=ref(2,'NPS','app')
test=ref(201,'Tour','xctest')
(schemes/'Tour.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
<BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">{app}</BuildActionEntry>
<BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">{test}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn" shouldUseLaunchSchemeArgsEnv="YES">
<Testables><TestableReference skipped="NO" parallelizable="NO">{test}</TestableReference></Testables>
<MacroExpansion>{app}</MacroExpansion></TestAction>
<LaunchAction buildConfiguration="Debug"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></LaunchAction>
</Scheme>''')
s=pathlib.Path('App.swift')
s.write_text(s.read_text().replace('struct ScannerApp: App {','struct ScannerApp: App {\n    init() { if CommandLine.arguments.contains("--sample") { seedTour() } }')+'\n'+pathlib.Path('Demo/Sample.swift').read_text())
tour=pathlib.Path('Demo/Tour.swift')
s.write_text(s.read_text().replace('if CommandLine.arguments.contains("--sample")', 'if CommandLine.arguments.contains("--field-report") { seedReport() } else if CommandLine.arguments.contains("--sample")')+'\n'+pathlib.Path('Demo/Report.swift').read_text())
tour.write_text(tour.read_text()+'\n'+pathlib.Path('Demo/Extras.swift').read_text())
