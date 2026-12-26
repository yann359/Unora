import subprocess,signal,time,os,threading
udid=os.environ['UDID']
def record():
 global p
 for _ in range(1500):
  if os.path.getsize("/tmp/cover.log") > 45:break
  time.sleep(0.25)
 p=subprocess.Popen(['xcrun','simctl','io',udid,'recordVideo','--codec=h264','--mask=ignored','footage/take.mp4'])
p=None
threading.Thread(target=record,daemon=True).start()
try:
 rc=subprocess.run(['xcodebuild','-project','ios/MusicDL.xcodeproj','-scheme','MusicDLVisual','-configuration','Debug','-destination','platform=iOS Simulator,id='+udid,'-parallel-testing-enabled','NO','-only-testing:MusicDLUITests/NativeVisualTests/testStudio','-resultBundlePath','Take.xcresult','CODE_SIGNING_ALLOWED=YES','CODE_SIGN_IDENTITY=-','test-without-building'],timeout=850).returncode
finally:
 if p and p.poll() is None:
  p.send_signal(signal.SIGINT)
  try:p.wait(timeout=15)
  except subprocess.TimeoutExpired:p.kill()
raise SystemExit(rc)


