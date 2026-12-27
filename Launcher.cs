using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Windows.Forms;
class PocketLens {
 [STAThread] static void Main() {
  using (var gate = new Mutex(false, "Local\\PocketLensDesktop110")) {
   try {
    if (!gate.WaitOne(0)) { MessageBox.Show("Pocket Lens is already running. Press F8 or use its tray icon.", "Pocket Lens"); return; }
   } catch(AbandonedMutexException) {}
   try {
    var dir = AppDomain.CurrentDomain.BaseDirectory;
    var info = new ProcessStartInfo(Path.Combine(dir, "Runtime","node.exe"),"updater.cjs");
    info.WorkingDirectory=dir;
    info.CreateNoWindow=true;
    info.UseShellExecute=false;
    info.EnvironmentVariables.Remove("LENS_UPDATE_ROOT");
    info.EnvironmentVariables.Remove("LENS_INSTALL_ONLY");
    info.EnvironmentVariables.Remove("ELECTRON_RUN_AS_NODE");
    info.EnvironmentVariables["LENS_BUNDLE"]=dir.TrimEnd('\\');
    using (var p=Process.Start(info)) {
     p.WaitForExit();
     if (p.ExitCode!=0) MessageBox.Show("Exit any older copy from the tray, then open Pocket Lens again. If it still fails, run PocketLensSetup.exe to repair the installation.", "Pocket Lens");
    }
   } catch(Exception e) { MessageBox.Show(e.Message,"Pocket Lens"); }
   finally { gate.ReleaseMutex(); }
  }
 }
}
