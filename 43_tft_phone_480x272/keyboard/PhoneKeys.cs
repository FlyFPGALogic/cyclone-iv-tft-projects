using System;
using System.IO;
using System.Drawing;
using System.Diagnostics;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Threading;
using System.Windows.Forms;

// The foreground form receives ordinary WinForms events. No keyboard hooks.
sealed class PhoneKeys : ApplicationContext {
    const string Bird="43B17D", Tank="437A4B", Phone="435048";
    readonly Form window=new Form();
    readonly NotifyIcon tray=new NotifyIcon();
    readonly Label title=new Label(), hint=new Label(), status=new Label();
    readonly List<Keys> held=new List<Keys>();
    readonly ConcurrentQueue<string> queue=new ConcurrentQueue<string>();
    readonly AutoResetEvent signal=new AutoResetEvent(false);
    readonly string dir=AppDomain.CurrentDomain.BaseDirectory;
    readonly Thread worker;
    volatile bool stopping;
    string game="";
    volatile string refresh="";
    bool testing; static bool session;
    public PhoneKeys(bool test) {
        testing=test;
        window.Text="霓虹掌机";
        window.StartPosition=FormStartPosition.CenterScreen;
        window.ClientSize=new Size(430,255);
        window.FormBorderStyle=FormBorderStyle.FixedSingle;
        window.MaximizeBox=false;
        window.BackColor=Color.FromArgb(9,16,35);
        window.KeyPreview=true;
        Add(title,22,44,17,Color.FromArgb(89,239,220));
        Add(hint,77,115,11,Color.WhiteSmoke);
        Add(status,207,30,10,Color.FromArgb(153,194,225));
        window.KeyDown+=Down;
        window.KeyUp+=Up;
        window.Deactivate+=delegate { Release(); status.Text="按键已松开 · 切回此窗口继续"; };
        window.Activated+=delegate {status.Text="USB-Blaster  已连接   /   F10 退出游戏";};
        window.FormClosing+=delegate(object sender,FormClosingEventArgs e) {
            if(e.CloseReason==CloseReason.UserClosing && !stopping) {
                e.Cancel=true; LeaveGame(); window.Hide();
            }
        };
        IntPtr handle=window.Handle;
        var menu=new ContextMenuStrip();
        menu.Items.Add("显示游戏控制窗",null,delegate {ShowControl();});
        menu.Items.Add("退出键盘助手",null,delegate {ExitThread();});
        tray.ContextMenuStrip=menu;
        tray.Icon=SystemIcons.Application;
        tray.Text="霓虹掌机 · 等待开发板";
        tray.DoubleClick+=delegate {ShowControl();};
        tray.Visible=!testing;
        worker=new Thread(Loop);worker.IsBackground=true;worker.Start();
    }
    void Add(Label label,int y,int h,int size,Color color) {
        label.SetBounds(24,y,396,h);
        label.Font=new Font("Microsoft YaHei UI",size,size>12?FontStyle.Bold:FontStyle.Regular);
        label.ForeColor=color;window.Controls.Add(label);
    }
    void ShowControl() {
        if(game=="") return;
        window.WindowState=FormWindowState.Normal;
        window.Show();window.BringToFront();window.Activate();
    }
    void Change(string id) {
        if(stopping)return;
        string g=(id==Bird || id==Tank)?id:"";
        tray.Text="霓虹掌机 · "+(g==Bird?"飞鸟":g==Tank?"坦克":id==Phone?"桌面已连接":"等待开发板");
        if(g==game)return;
        Release();
        game=g;
        if(g==""){window.Hide();return;}
        bool bird=g==Bird;
        title.Text=window.Text=bird?"霓虹飞行   /   FLYING BIRD":"霓虹坦克   /   NEON TANK";
        hint.Text=(bird?"空格  /  ↑     起飞或抬升\n":"WASD  /  方向键     选难度或移动\n空格     开火，按住连发\n")+
            "Enter     开始、继续或重开\nP     暂停或继续          Esc     返回标题";
        status.Text="切回此窗口即可控制游戏";
        ShowControl();
    }
    static int Code(Keys k) {
        switch(k) {
            case Keys.W:case Keys.Up:return 8;
            case Keys.D:case Keys.Right:return 9;
            case Keys.S:case Keys.Down:return 10;
            case Keys.A:case Keys.Left:return 11;
            case Keys.Space:return 16;
            case Keys.Enter:return 32;
            case Keys.P:return 64;
            case Keys.Escape:return 128;
            default:return 0;
        }
    }
    void Send(string packet) {queue.Enqueue(packet);signal.Set();}
    void UpdateMask() {
        int mask=0;
        foreach(Keys key in held) {
            int c=Code(key);
            if(c<16) mask &= 240;
            mask|=c;
        }
        string packet="A57C00"+mask.ToString("X2");
        refresh=mask==0?"":packet;
        Send(packet);
    }
    void Release() {
        held.Clear();refresh="";
        if(game==Tank)Send("A57C0000");
    }
    void LeaveGame() {
        Release();
        if(game!="")Send(game==Bird?"F17B0005":"A57C0004");
    }
    void Down(object sender,KeyEventArgs e) {
        if(game=="" || e.Control || e.Alt)return;
        if(e.KeyCode==Keys.F10){e.SuppressKeyPress=true;LeaveGame();return;}
        int c=Code(e.KeyCode);
        if(c==0)return;
        e.SuppressKeyPress=true;
        if(held.Contains(e.KeyCode))return;
        held.Add(e.KeyCode);
        if(game==Tank)UpdateMask();
        else {
            int b=c==16 || e.KeyCode==Keys.Up?1:c==64?2:c==128?3:c==32?4:0;
            if(b!=0)Send("F17B000"+b);
        }
    }
    void Up(object sender,KeyEventArgs e) {
        if(held.Remove(e.KeyCode) && game==Tank)UpdateMask();
    }
    void Loop() {
        string last=""; int misses=0;
        while(!stopping) {
            using(var p=new Process()) {
                try {
                    var answers=new BlockingCollection<string>();
                    p.StartInfo=new ProcessStartInfo(@"D:\quartus\quartus\bin64\quartus_stp.exe","-t bridge.tcl");
                    p.StartInfo.WorkingDirectory=dir; p.StartInfo.CreateNoWindow=true;
                    p.StartInfo.UseShellExecute=false;
                    p.StartInfo.RedirectStandardInput=true;
                    p.StartInfo.RedirectStandardOutput=true;
                    p.StartInfo.RedirectStandardError=true;
                    p.OutputDataReceived+=delegate {};
                    p.ErrorDataReceived+=delegate(object sender,DataReceivedEventArgs e) {
                        if(e.Data==null)answers.Add("end");
                        else if(e.Data.StartsWith("PHONE "))answers.Add(e.Data.Substring(6));
                    };
                    p.Start();p.BeginOutputReadLine();p.BeginErrorReadLine();
                    while(!stopping) {
                        string packet,state;
                        if(!queue.TryDequeue(out packet)) {
                            packet=refresh;
                            if(packet=="")packet="status";
                        }
                        p.StandardInput.WriteLine(packet);p.StandardInput.Flush();
                        if(!answers.TryTake(out state,15000) || state=="end")break;
                        string id=state.Length==8?state.Substring(0,6):"";
                        bool known=id==Bird || id==Tank || id==Phone;
                        if(session && id!=Bird && id!=Tank)break;
                        if(!known)id="";
                        if(id!=last) {
                            last=id;
                            string value=id;
                            window.BeginInvoke((Action)delegate{ Change(value); });
                        }
                        if(known)misses=0;
                        else if(state!="offline" && ++misses>=4)break;
                        if(testing && known) TestStep(state);
                        if(queue.IsEmpty)signal.WaitOne(state=="offline"?1800:!known?120:id==Phone?2000:refresh==""?95:50);
                    }
                } catch(Exception) {
                    if(stopping)return;
                } finally {
                    try {
                        p.StandardInput.WriteLine("quit");p.StandardInput.Close();
                        if(!p.WaitForExit(1800))p.Kill();
                    } catch(Exception){}
                }
            }
            if(stopping)return;
            if(session){window.BeginInvoke((Action)delegate{ExitThread();});return;}last="";misses=0;
            window.BeginInvoke((Action)delegate{Change("");});
            signal.WaitOne(1400);
        }
    }
    protected override void ExitThreadCore() {
        Release();stopping=true;signal.Set();
        tray.Visible=false;tray.Dispose();
        worker.Join(2400);
        window.Dispose();
        base.ExitThreadCore();
    }
    int step;
    void TestStep(string state) {
        string[] expected={"43504807","43B17D00","43B17D01","43B17D02","43504807","437A4B00","437A4B01","437A4B02","43504807"};
        if(step>=expected.Length || state!=expected[step])return;
        window.Invoke((Action)delegate {
            File.AppendAllText(Path.Combine(dir,"control-test.log"),step+" "+state+" visible="+window.Visible+" focus="+window.ContainsFocus+Environment.NewLine);
            switch(step++) {
                case 0:Send("43504802");break;
                case 1:Press(Keys.Space);break;
                case 2:Press(Keys.P);break;
                case 3:LeaveGame();break;
                case 4:Send("43504803");break;
                case 5:Press(Keys.Enter);break;
                case 6:Press(Keys.P);break;
                case 7:LeaveGame();break;
                case 8:window.BeginInvoke((Action)delegate{ExitThread();});break;
            }
        });
    }
    void Press(Keys key) {
        Down(window,new KeyEventArgs(key)); Up(window,new KeyEventArgs(key));
    }
    [STAThread] static int Main(string[] args) {
        bool unique;
        using(var one=new Mutex(true,@"Local\NeonPhoneKeys43",out unique)) {
            if(!unique)return 2;
            Application.EnableVisualStyles();
            bool test=args.Length==1 && args[0]=="--test";
            session=args.Length==1 && args[0]=="--session";
            var app=new PhoneKeys(test);
            using(var end=new EventWaitHandle(false,EventResetMode.ManualReset,@"Local\Phone43EndSession")) {
            var closeTimer=new System.Windows.Forms.Timer();
            if(session) {
                closeTimer.Interval=200;
                closeTimer.Tick+=delegate {if(end.WaitOne(0))app.ExitThread();};
                closeTimer.Start();
            }
            var timer=new System.Windows.Forms.Timer();
            if(test) {
                timer.Interval=52000;timer.Tick+=delegate{app.ExitThread();};timer.Start();
            }
            Application.Run(app);timer.Dispose();closeTimer.Dispose();}
            return test && app.step!=9?1:0;
        }
    }
}


