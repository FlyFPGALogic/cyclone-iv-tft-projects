using System;
using System.IO;
using System.Diagnostics;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Drawing;
using System.Windows.Forms;
using System.Threading;

class TankKeys {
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
    static int Code(Keys k) {
        switch(k) {
            case Keys.W: case Keys.Up: return 8;
            case Keys.D: case Keys.Right: return 9;
            case Keys.S: case Keys.Down: return 10;
            case Keys.A: case Keys.Left: return 11;
            case Keys.Space: return 16;
            case Keys.Enter: return 32;
            case Keys.P: return 64;
            case Keys.Escape: return 128;
            default: return 0;
        }
    }
    static List<Keys> held=new List<Keys>();
    static int Mask() {
        int mask=0;
        foreach(Keys k in held) {
            int c=Code(k);
            if(c<16) mask &= 240;
            mask |= c;
        }
        return mask;
    }
    static void Update(Form f) {
        try { Send(Mask().ToString("X2")); }
        catch(IOException) { f.Close(); }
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
        f.Text="霓虹坦克  |  USB-Blaster";
        f.BackColor=Color.FromArgb(10,14,40);
        f.ClientSize=new Size(450,310);
        f.StartPosition=FormStartPosition.CenterScreen;
        f.FormBorderStyle=FormBorderStyle.FixedSingle;
        f.MaximizeBox=false;
        Color mint=Color.FromArgb(77,255,208);
        TextAt(f,"Neon Tank    /    键盘控制",22,17,mint);
        TextAt(f,"WASD  /  方向键    选择难度、移动",80,12,Color.White);
        TextAt(f,"Space                       按住连发",119,12,Color.White);
        TextAt(f,"Enter                         开始、继续、重开",158,12,Color.White);
        TextAt(f,"P   暂停、继续          Esc   返回标题",197,12,Color.White);
        Label note=TextAt(f,"已连接 · 请保持此窗口在前台",255,11,mint);
        f.KeyPreview=true;
        f.KeyDown+=delegate(object o, KeyEventArgs e) {
            if(Code(e.KeyCode)==0 || e.Alt || e.Control) return;
            e.SuppressKeyPress=true;
            if(held.Contains(e.KeyCode)) return;
            held.Add(e.KeyCode);
            Update(f);
        };
        f.KeyUp+=delegate(object o, KeyEventArgs e) {
            if(held.Remove(e.KeyCode)) Update(f);
        };
        f.Deactivate+=delegate {held.Clear(); Update(f); note.Text="已松开全部按键 · 点击此窗口恢复控制";};
        f.Activated+=delegate {note.Text="已连接 · 请保持此窗口在前台";};
        System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();
        timer.Interval=64;
        timer.Tick+=delegate {
            if(stp.HasExited) f.Close();
            else if(held.Count>0) Update(f);
        };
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
                else if(e.Data.StartsWith("TANK_")) replies.Add(e.Data);
                else Console.WriteLine(e.Data);
            };
            started=stp.Start();
            stp.BeginOutputReadLine(); stp.BeginErrorReadLine();
            Console.WriteLine("Connected: "+Read("TANK_READY "));
            Play();
            return 0;
        } catch(Exception e) {Console.Error.WriteLine(e.Message);return 1;}
        finally {
            if(started && !stp.HasExited) {
                try {Send("00"); Send("quit");stp.StandardInput.Close();} catch(IOException) {}
                if(!stp.WaitForExit(3000)) stp.Kill();
            }
        }
    }
}


