using System;
using System.IO;
using System.Drawing;
using System.Diagnostics;
using System.Threading;
using System.Windows.Forms;

sealed class GameWatch : ApplicationContext {
    readonly NotifyIcon tray = new NotifyIcon();
    readonly string dir=AppDomain.CurrentDomain.BaseDirectory;
    readonly ManualResetEvent stop=new ManualResetEvent(false);
    readonly Thread worker;
    readonly EventWaitHandle quit=new EventWaitHandle(false,EventResetMode.AutoReset,@"Local\Phone43StopWatch");
    readonly System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();
    public GameWatch() {
        var menu=new ContextMenuStrip();
        menu.Items.Add("停止检测并退出",null,delegate {ExitThread();});
        tray.Icon=SystemIcons.Information;
        tray.Text="触屏游戏检测 · 等待飞鸟或坦克";
        tray.ContextMenuStrip=menu;
        tray.Visible=true;
        timer.Interval=250;
        timer.Tick+=delegate {if(quit.WaitOne(0))ExitThread();};
        timer.Start();
        worker=new Thread(Run);
        worker.IsBackground=true;
        worker.Start();
    }
    void Run() {
        while(!stop.WaitOne(0)) {
            using(var p=new Process()) {
                try {
                    p.StartInfo=new ProcessStartInfo(@"D:\quartus\quartus\bin64\quartus_stp.exe","-t probe.tcl");
                    p.StartInfo.WorkingDirectory=dir;
                    p.StartInfo.UseShellExecute=false;
                    p.StartInfo.CreateNoWindow=true;
                    p.StartInfo.RedirectStandardInput=true;
                    p.StartInfo.RedirectStandardOutput=true;
                    p.StartInfo.RedirectStandardError=true;
                    p.OutputDataReceived+=delegate {};
                    p.Start(); p.BeginOutputReadLine();
                    while(!stop.WaitOne(0)) {
                        p.StandardInput.WriteLine("probe");
                        p.StandardInput.Flush();
                        string line;
                        do {line=p.StandardError.ReadLine();} while(line!=null && !line.StartsWith("PROBE "));
                        if(line==null || stop.WaitOne(0))break;
                        if(line.Length==14 && (line.StartsWith("PROBE 43B17D") || line.StartsWith("PROBE 437A4B"))) {
                            using(var end=new EventWaitHandle(false,EventResetMode.ManualReset,@"Local\Phone43EndSession"))
                            using(var keys=Process.Start(new ProcessStartInfo(Path.Combine(dir,"PhoneKeys.exe"),"--session"){WorkingDirectory=dir,UseShellExecute=false})) {
                                while(!keys.WaitForExit(200)) {
                                    if(stop.WaitOne(0)) {
                                        end.Set();
                                        return;
                                    }
                                }
                            }
                        }
                        if(stop.WaitOne(2000))break;
                    }
                } catch(Exception ex) {
                    try {File.WriteAllText(Path.Combine(dir,"watch-error.log"),ex.Message);}catch{}
                } finally {
                    try {p.StandardInput.Close();}catch{}
                    try {if(!p.WaitForExit(500))p.Kill();}catch{}
                }
            }
            if(stop.WaitOne(2000))return;
        }
    }
    protected override void ExitThreadCore() {
        timer.Dispose();quit.Dispose();stop.Set();worker.Join(1500);
        tray.Visible=false;tray.Dispose();
        base.ExitThreadCore();
    }
    [STAThread] static void Main() {
        bool unique;
        using(var m=new Mutex(true,@"Local\GameWatch43",out unique)) {
            if(!unique)return;
            Application.EnableVisualStyles();
            Application.Run(new GameWatch());
        }
    }
}

