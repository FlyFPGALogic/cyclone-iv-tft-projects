using System;
using System.IO;
using System.Diagnostics;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Drawing;
using System.Windows.Forms;
using System.Threading;

class BirdKeys {
    static Process stp = new Process();
    static BlockingCollection<string> replies = new BlockingCollection<string>();
    static string Read(string prefix) {
        string line;
        if (!replies.TryTake(out line,15000) || !line.StartsWith(prefix))
            throw new Exception("JTAG 未响应。请检查 USB-Blaster、板卡供电及游戏版本，关闭其他下载窗口。");
        return line.Substring(prefix.Length);
    }
    static void Send(string s) {
        stp.StandardInput.WriteLine(s);
        stp.StandardInput.Flush();
    }
    static string ActionFor(Keys k) {
        switch(k) {
            case Keys.Space: case Keys.Up: return "1";
            case Keys.P: return "2";
            case Keys.Escape: return "3";
            case Keys.Enter: return "4";
            default: return null;
        }
    }
    static int[] State() {
        Send("status");
        string s=Read("BIRD_STATE ");
        Console.WriteLine("mode y age count: "+s);
        return Array.ConvertAll(s.Split(' '),int.Parse);
    }
    static int[] Check(Keys key,int expected) {
        Console.WriteLine(key);
        Send(ActionFor(key));
        Thread.Sleep(45);
        int[] s=State();
        if(s[0]!=expected) throw new Exception("Unexpected mode");
        return s;
    }
    static void Test() {
        Check(Keys.Escape,0);
        Check(Keys.Enter,1);
        Thread.Sleep(290);
        int[] before=State();
        int[] after=Check(Keys.Up,1);
        if(after[1]>=before[1]) throw new Exception("Bird did not rise");
        int[] paused=Check(Keys.P,2);
        Thread.Sleep(130);
        int[] still=State();
        if(paused[1]!=still[1] || paused[2]!=still[2]) throw new Exception("Pause failed");
        Check(Keys.P,1);
        Check(Keys.Escape,0);
        Check(Keys.Space,1);
        Thread.Sleep(1600);
        if(State()[0]!=3) throw new Exception("Expected loss");
        Check(Keys.Enter,1);
        Check(Keys.Escape,0);
        Console.WriteLine("PASS JTAG keyboard");
    }
    static Label TextAt(Form f,string text,int top,int size,Color color) {
        Label l=new Label();
        l.SetBounds(26,top,405,36);
        l.Text=text; l.Font=new Font("Microsoft YaHei UI",size,FontStyle.Bold);
        l.ForeColor=color; f.Controls.Add(l); return l;
    }
    static void Play() {
        Application.EnableVisualStyles();
        Form f=new Form();
        f.Text="霓虹飞行  |  USB-Blaster";
        f.BackColor=Color.FromArgb(10,14,40);
        f.ClientSize=new Size(450,310);
        f.StartPosition=FormStartPosition.CenterScreen;
        f.FormBorderStyle=FormBorderStyle.FixedSingle;
        f.MaximizeBox=false;
        Color mint=Color.FromArgb(77,255,208);
        TextAt(f,"FLYING BIRD    /    键盘控制",22,17,mint);
        TextAt(f,"Space   /   ↑       起飞、抬升、重开",80,12,Color.White);
        TextAt(f,"Enter                 开始、继续、重开",119,12,Color.White);
        TextAt(f,"P                        暂停、继续",158,12,Color.White);
        TextAt(f,"Esc                     返回标题",197,12,Color.White);
        Label note=TextAt(f,"已连接 · 请保持此窗口在前台",255,11,mint);
        HashSet<Keys> held=new HashSet<Keys>();
        f.KeyPreview=true;
        f.KeyDown+=delegate(object o, KeyEventArgs e) {
            string action=ActionFor(e.KeyCode);
            if(action==null || e.Alt || e.Control) return;
            e.SuppressKeyPress=true;
            if(!held.Add(e.KeyCode)) return;
            try {
                Send(action);
                note.Text="已发送   /   "+e.KeyCode;
            } catch(IOException) { f.Close(); }
        };
        f.KeyUp+=delegate(object o, KeyEventArgs e) {held.Remove(e.KeyCode);};
        f.Deactivate+=delegate {held.Clear(); note.Text="控制已停用 · 点击此窗口恢复";};
        f.Activated+=delegate { note.Text="已连接 · 请保持此窗口在前台"; };
        System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();
        timer.Interval=500;
        timer.Tick+=delegate { if(stp.HasExited) f.Close(); };
        timer.Start();
        Application.Run(f);
        timer.Dispose();
        if(stp.HasExited) throw new Exception("JTAG 连接中断，请重新启动。");
    }
    [STAThread] static int Main(string[] args) {
        bool started=false;
        try {
            string path=@"D:\quartus\quartus\bin64\quartus_stp.exe";
            stp.StartInfo=new ProcessStartInfo(File.Exists(path)?path:"quartus_stp.exe","-t bridge.tcl");
            stp.StartInfo.WorkingDirectory=AppDomain.CurrentDomain.BaseDirectory;
            stp.StartInfo.UseShellExecute=false;
            stp.StartInfo.RedirectStandardInput=true;
            stp.StartInfo.RedirectStandardOutput=true;
            stp.StartInfo.RedirectStandardError=true;
            stp.OutputDataReceived+=delegate(object sender,DataReceivedEventArgs e){ if(e.Data!=null && e.Data.Contains("Error")) Console.WriteLine(e.Data); };
            stp.ErrorDataReceived+=delegate(object sender,DataReceivedEventArgs e){
                if(e.Data==null) replies.Add("EOF");
                else if(e.Data.StartsWith("BIRD_")) replies.Add(e.Data);
                else Console.WriteLine(e.Data);
            };
            started=stp.Start();
            stp.BeginOutputReadLine(); stp.BeginErrorReadLine();
            Console.WriteLine("Connected: "+Read("BIRD_READY "));
            if(args.Length==1 && args[0]=="--test") Test(); else Play();
            return 0;
        } catch(Exception e) {Console.Error.WriteLine(e.Message);return 1;}
        finally {
            if(started && !stp.HasExited) {
                try {Send("quit");stp.StandardInput.Close();} catch(IOException) {}
                if(!stp.WaitForExit(3000)) stp.Kill();
            }
        }
    }
}

