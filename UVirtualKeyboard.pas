unit UVirtualKeyboard;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls,
  System.Math;

type
  { Définition d'une touche virtuelle du clavier affiché }
  TKeyDef = record
    Rect: TRect; { Rectangle de dessin et hit test }
    { Texte affiché sur la touche (ex: 'a', 'Shift', 'Space') }
    LabelText: string;
    { Virtual key (0 si on envoie un WM_CHAR) }
    VK: Word;
    { Caractère sans Shift }
    CharNormal: Char;
    { Caractère avec Shift }
    CharShift: Char;
    { Indique si la touche est basculante (Shift/CapsLock) }
    IsToggle: Boolean;
  end;

  TForm1 = class(TForm)
    Vkeyboard: TPaintBox;
    Editor: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure VkeyboardPaint(Sender: TObject);
    procedure VkeyboardMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure VkeyboardMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FormResize(Sender: TObject);

  private
    { Tableau des touches construites }
    FKeys: TArray<TKeyDef>;
    { Index de la touche visuellement pressée (-1 si aucune) }
    FPressedIndex: Integer;
    { État temporaire du Shift (appui) }
    FShiftDown: Boolean;
    { État CapsLock (non géré par OS ici, mais possible) }
    FCapsOn: Boolean;
    { Handle du contrôle qui avait le focus au MouseDown }
    FTargetHandle: HWND;
    { Construit la géométrie et propriétés des touches }
    procedure BuildKeys;
    { Retourne l'index de la touche sous (X,Y) }
    function HitKeyIndex(X, Y: Integer): Integer;
    { Envoie la touche au contrôle cible }
    procedure SendKeyByIndex(Index: Integer);
    { Bascule l'état Shift }
    procedure ToggleShift;
    { Invalide/Redessine la touche (simple) }
    procedure InvalidateKey(Index: Integer);

  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

procedure TForm1.FormCreate(Sender: TObject);
begin
  FPressedIndex := -1; { Aucune touche pressée visuellement }
  FShiftDown := False; { Shift non appuyé }
  FCapsOn := False; { CapsLock éteint par défaut }
  FTargetHandle := 0; { Pas de cible mémorisée }
  BuildKeys; { Construire la disposition des touches }
  Vkeyboard.Invalidate; { Forcer le dessin initial }
end;

procedure TForm1.FormResize(Sender: TObject);
begin
  { Reconstruire la grille de touches lors du redimensionnement }
  BuildKeys;
  Vkeyboard.Invalidate;
end;

procedure TForm1.BuildKeys;
type
  TStringArr = TArray<string>;
var
  Rows: TArray<TStringArr>;
  R, K, totalKeys, Margin, H, Y: Integer;
  RowUnits, UnitWidth, UsedX, Idx, RealUnitWidth, AddPixels: Integer;
  LabelText: string;
  Factor: Integer;

  { Variables pour centrage et distribution des pixels restants }
  AvailableWidth, TotalUnitsWidth, BaseUnitWidth, ExtraPixels, IUnit: Integer;
  StartX: Integer;
begin
  Margin := 6;

  { Définition des lignes du clavier (4 lignes ici) }
  Rows := TArray<TStringArr>.Create(TArray<string>.Create('1', '2', '3', '4',
    '5', '6', '7', '8', '9', '0'), TArray<string>.Create('q', 'w', 'e', 'r',
    't', 'y', 'u', 'i', 'o', 'p'), TArray<string>.Create('a', 's', 'd', 'f',
    'g', 'h', 'j', 'k', 'l', 'Back'), TArray<string>.Create('Shift', 'z', 'x',
    'c', 'v', 'Space', 'b', 'n', 'm', 'Enter'));

  { Calculer nombre total de touches pour dimensionner FKeys }
  totalKeys := 0;
  for R := 0 to High(Rows) do
    Inc(totalKeys, Length(Rows[R]));

  SetLength(FKeys, totalKeys);

  { Hauteur des touches (même pour toutes les lignes) }
  H := Max(28, (Vkeyboard.Height - Margin * (Length(Rows) + 1))
    div Length(Rows));

  Idx := 0;
  Y := Margin;
  for R := 0 to High(Rows) do
  begin
    { Calculer unités totales de la ligne (facteurs) }
    RowUnits := 0;
    for K := 0 to High(Rows[R]) do
    begin
      LabelText := Rows[R][K];
      if SameText(LabelText, 'Space') then
        Factor := 6
      else if SameText(LabelText, 'Shift') or SameText(LabelText, 'Enter') or
        SameText(LabelText, 'Back') then
        Factor := 2
      else
        Factor := 1;
      Inc(RowUnits, Factor);
    end;

    { Largeur disponible pour la ligne (sans marges latérales internes) }
    AvailableWidth := Vkeyboard.Width - Margin * (Length(Rows[R]) + 1);
    if AvailableWidth < 20 then
      AvailableWidth := 20;

    { Largeur de base d'une unité et pixels restants }
    BaseUnitWidth := AvailableWidth div RowUnits;
    if BaseUnitWidth < 20 then
      BaseUnitWidth := 20; { Largeur minimale d'une unité }
    TotalUnitsWidth := BaseUnitWidth * RowUnits;
    ExtraPixels := AvailableWidth - TotalUnitsWidth; { Reste à répartir }

    { Centrer la ligne horizontalement }
    StartX := Margin + (AvailableWidth - (BaseUnitWidth * RowUnits +
      ExtraPixels)) div 2;

    UsedX := StartX;
    IUnit := 0;
    for K := 0 to High(Rows[R]) do
    begin
      LabelText := Rows[R][K];
      if SameText(LabelText, 'Space') then
        Factor := 6
      else if SameText(LabelText, 'Shift') or SameText(LabelText, 'Enter') or
        SameText(LabelText, 'Back') then
        Factor := 2
      else
        Factor := 1;

      { Calculer largeur réelle pour cette touche en tenant compte des extraPixels }
      { On distribue 1 pixel supplémentaire par unité tant qu'il en reste }
      RealUnitWidth := BaseUnitWidth;
      AddPixels := 0;

      if ExtraPixels > 0 then
      begin
        { Distribuer sur les premières unités ; on peut donner jusqu'à factor pixels à cette touche }
        AddPixels := Min(ExtraPixels, Factor);
        Dec(ExtraPixels, AddPixels);
      end;
      var
      keyWidth := RealUnitWidth * Factor + AddPixels;

      { Définir le rectangle de la touche }
      FKeys[Idx].Rect := Rect(UsedX, Y, UsedX + keyWidth, Y + H);
      FKeys[Idx].LabelText := LabelText;
      FKeys[Idx].VK := 0;
      FKeys[Idx].CharNormal := #0;
      FKeys[Idx].CharShift := #0;
      FKeys[Idx].IsToggle := False;

      { Propriétés selon le label (VK, caractères, toggle) }
      if SameText(LabelText, 'Back') then
        FKeys[Idx].VK := VK_BACK
      else if SameText(LabelText, 'Enter') then
        FKeys[Idx].VK := VK_RETURN
      else if SameText(LabelText, 'Space') then
        FKeys[Idx].CharNormal := ' '
      else if SameText(LabelText, 'Shift') then
        FKeys[Idx].IsToggle := True
      else if Length(LabelText) = 1 then
      begin
        FKeys[Idx].CharNormal := LabelText[1];
        if LabelText[1] in ['0' .. '9'] then
        begin
          { Définir les caractères Shift pour les chiffres }
          case LabelText[1] of
            '1':
              FKeys[Idx].CharShift := '!';
            '2':
              FKeys[Idx].CharShift := '@';
            '3':
              FKeys[Idx].CharShift := '#';
            '4':
              FKeys[Idx].CharShift := '$';
            '5':
              FKeys[Idx].CharShift := '%';
            '6':
              FKeys[Idx].CharShift := '^';
            '7':
              FKeys[Idx].CharShift := '&';
            '8':
              FKeys[Idx].CharShift := '*';
            '9':
              FKeys[Idx].CharShift := '(';
            '0':
              FKeys[Idx].CharShift := ')';
          end;
        end
        else
          { Pour les lettres, CharShift est la majuscule }
          FKeys[Idx].CharShift := UpCase(LabelText[1]);
      end;

      Inc(UsedX, keyWidth + Margin);
      Inc(Idx);
    end;

    Inc(Y, H + Margin);
  end;
end;

procedure TForm1.VkeyboardPaint(Sender: TObject);
var
  I, tX, tY: Integer;
  R: TRect;
  Lab: string;
  IsPressed: Boolean;
begin
  with Vkeyboard.Canvas do
  begin
    { Fond du PaintBox }
    Brush.Color := clBtnFace;
    FillRect(Vkeyboard.ClientRect);
    Font.Name := 'Segoe UI';
    Font.Size := 10;

    { Dessiner chaque touche }
    for I := 0 to High(FKeys) do
    begin
      R := FKeys[I].Rect;
      IsPressed := (I = FPressedIndex);

      { Couleur de fond différente si pressée }
      if IsPressed then
        Brush.Color := RGB(200, 200, 255)
      else
        Brush.Color := clWhite;
      Pen.Color := clBlack;
      RoundRect(R.Left, R.Top, R.Right, R.Bottom, 6, 6);

      { Choisir le texte à afficher selon Shift/Caps }
      Lab := FKeys[I].LabelText;
      if (FKeys[I].CharNormal <> #0) then
      begin
        if FShiftDown then
          Lab := FKeys[I].CharShift
        else if FCapsOn and (FKeys[I].CharNormal in ['a' .. 'z', 'A' .. 'Z'])
        then
          Lab := UpCase(FKeys[I].CharNormal)
        else
          Lab := FKeys[I].CharNormal;
      end;

      { Centrer le texte dans le rectangle }
      tX := (R.Left + R.Right - TextWidth(Lab)) div 2;
      tY := (R.Top + R.Bottom - TextHeight(Lab)) div 2;
      TextOut(tX, tY, Lab);
    end;
  end;
end;

function TForm1.HitKeyIndex(X, Y: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FKeys) do
    if PtInRect(FKeys[I].Rect, Point(X, Y)) then
      Exit(I); { Retourne le premier index trouvé }
end;

procedure TForm1.InvalidateKey(Index: Integer);
begin
  if (Index >= 0) and (Index <= High(FKeys)) then
    Vkeyboard.Invalidate; { Redessine tout le PaintBox }
end;

procedure TForm1.ToggleShift;
begin
  FShiftDown := not FShiftDown;
  Vkeyboard.Invalidate; { Mise à jour visuelle immédiate }
end;

procedure TForm1.SendKeyByIndex(Index: Integer);

var
  Ch: Char;
  H: HWND;
  VK: Word;
  Ctrl: TWinControl;
begin
  if Index < 0 then
    Exit;
  VK := FKeys[Index].VK;

  { Priorité : handle mémorisé (contrôle qui avait le focus au MouseDown) }
  H := FTargetHandle;

  { Si handle invalide, essayer de retrouver le contrôle actuellement focusé }
  if not IsWindow(H) then
  begin
    Ctrl := FindControl(GetFocus);
    if Assigned(Ctrl) then
      H := Ctrl.Handle
    else if Assigned(Screen.ActiveControl) then
      H := Screen.ActiveControl.Handle;
  end;

  { Si toujours invalide, rien à faire }
  if not IsWindow(H) then
    Exit;

  { Touches spéciales : envoyer WM_CHAR pour Backspace et Enter (fiable pour Memo/Edit) }
  if VK <> 0 then
  begin
    if VK = VK_BACK then
      PostMessage(H, WM_CHAR, WPARAM(Ord(#8)), 0) { Backspace }
    else if VK = VK_RETURN then
      PostMessage(H, WM_CHAR, WPARAM(Ord(#13)), 0) { Enter }
    else
    begin
      { Autres VK : envoyer keydown/up }
      PostMessage(H, WM_KEYDOWN, VK, 0);
      PostMessage(H, WM_KEYUP, VK, 0);
    end;
    { Après envoi, on peut réinitialiser la cible mémorisée }
    FTargetHandle := 0;
    Exit;
  end;

  { Caractères normaux }
  if FKeys[Index].CharNormal = #0 then
    Exit;

  { Déterminer le caractère à envoyer selon Shift/Caps }
  if FShiftDown then
    Ch := FKeys[Index].CharShift
  else if FCapsOn and (FKeys[Index].CharNormal in ['a' .. 'z', 'A' .. 'Z']) then
    Ch := UpCase(FKeys[Index].CharNormal)
  else
    Ch := FKeys[Index].CharNormal;

  { Envoyer WM_CHAR au handle déterminé }
  PostMessage(H, WM_CHAR, WPARAM(Ord(Ch)), 0);

  { Relâcher Shift temporaire si nécessaire (Shift non toggle) }
  if FShiftDown and not FKeys[Index].IsToggle then
  begin
    FShiftDown := False;
    Vkeyboard.Invalidate;
  end;

  { Réinitialiser la cible mémorisée }
  FTargetHandle := 0;
end;

procedure TForm1.VkeyboardMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
begin
  { Mémoriser le contrôle qui avait le focus AVANT que le PaintBox ne prenne le focus }
  FTargetHandle := GetFocus;

  Idx := HitKeyIndex(X, Y);
  if Idx < 0 then
    Exit;

  { Marquer visuellement la touche pressée }
  FPressedIndex := Idx;
  InvalidateKey(Idx);

  { Si touche basculante (Shift), basculer l'état et ne pas laisser l'effet pressé }
  if FKeys[Idx].IsToggle then
  begin
    ToggleShift;
    FPressedIndex := -1;
    Exit;
  end;
end;

{ MouseUp : relâchement visuel et envoi unique de la touche
  Envoi de la touche au MouseUp uniquement si on relâche sur la même touche }
procedure TForm1.VkeyboardMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
begin
  Idx := HitKeyIndex(X, Y);

  { Retirer l'effet visuel de la touche pressée }
  if FPressedIndex <> -1 then
  begin
    InvalidateKey(FPressedIndex);
    FPressedIndex := -1;
  end;

  { Envoyer la touche une seule fois au MouseUp si on a relâché sur la même touche }
  if (Idx >= 0) and (FKeys[Idx].VK = 0) and not FKeys[Idx].IsToggle then
    SendKeyByIndex(Idx)
  else if (Idx >= 0) and (FKeys[Idx].VK <> 0) then
    SendKeyByIndex(Idx);
end;

end.
