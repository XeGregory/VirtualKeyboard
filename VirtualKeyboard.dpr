program VirtualKeyboard;

uses
  Vcl.Forms,
  UVirtualKeyboard in 'UVirtualKeyboard.pas' {Form1};

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
