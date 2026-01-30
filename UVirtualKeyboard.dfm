object Form1: TForm1
  Left = 0
  Top = 0
  Caption = 'Clavier virtuel'
  ClientHeight = 424
  ClientWidth = 618
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poDesktopCenter
  OnCreate = FormCreate
  OnResize = FormResize
  TextHeight = 15
  object Vkeyboard: TPaintBox
    Left = 0
    Top = 223
    Width = 618
    Height = 201
    Align = alBottom
    OnMouseDown = VkeyboardMouseDown
    OnMouseUp = VkeyboardMouseUp
    OnPaint = VkeyboardPaint
    ExplicitLeft = 56
    ExplicitTop = 152
    ExplicitWidth = 449
  end
  object Editor: TMemo
    Left = 0
    Top = 0
    Width = 618
    Height = 223
    Align = alClient
    TabOrder = 0
    ExplicitLeft = 152
    ExplicitTop = 88
    ExplicitWidth = 185
    ExplicitHeight = 89
  end
end
