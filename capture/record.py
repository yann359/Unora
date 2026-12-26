import subprocess,signal,time,os
udid=os.environ['UDID']
p=subprocess.Popen(['xcrun','simctl','io',udid,'recordVideo','--codec=h264','--mask=ignored','footage/take.mp4'])
time.sleep(2)
try:
 rc=subprocess.run(['xcodebuild','-project','ios/MusicDL.xcodeproj','-scheme','MusicDLVisual','-configuration','Debug','-destination','platform=iOS Simulator,id='+udid,'-parallel-testing-enabled','NO','-only-testing:MusicDLUITests/NativeVisualTests/testStudio','-resultBundlePath','Take.xcresult','CODE_SIGNING_ALLOWED=YES','CODE_SIGN_IDENTITY=-','test-without-building'],timeout=320).returncode
finally:
 if p.poll() is None:
  p.send_signal(signal.SIGINT)
  try:p.wait(timeout=15)
  except subprocess.TimeoutExpired:p.kill()
raise SystemExit(rc)

