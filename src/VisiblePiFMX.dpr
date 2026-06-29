program VisiblePiFMX;

uses
  System.StartUpCopy,
  FMX.Forms,
  VisiblePiMain in 'VisiblePiMain.pas' {Form38};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm38, Form38);
  Application.Run;
end.
