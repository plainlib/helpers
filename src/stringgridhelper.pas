//-----------------------------------------------------------------------------------
//  Helpers Package © 2026 by Alexander Tverskoy
//  Licensed under the MIT License
//  You may obtain a copy of the License at https://opensource.org/licenses/MIT
//-----------------------------------------------------------------------------------

unit StringGridHelper;

{$mode objfpc}{$H+}

interface

uses
  Forms,
  Types,
  Classes,
  Controls,
  Dialogs,
  StdCtrls,
  SysUtils,
  Graphics,
  Math,
  Grids,
  Clipbrd,
  LazUTF8,
  LCLIntf,
  LMessages,
  LCLType,
  Themes,
  colorhelper;

type
  { TGridDrawColors }

  TGridDrawColors = record
    Highlight: TColor;
    LineBreak: TColor;
    Hint: TColor;
    HintBack: TColor;
  end;

  { TGridScrollState }

  // Saved viewport scroll position of a grid
  TGridScrollState = record
    LeftCol: integer;
    TopRow: integer;
    HorzPixel: integer;
    VertPixel: integer;
  end;

  { TStringGridHelper }

  TStringGridHelper = class helper for TStringGrid
  public
    // Paste TSV text from clipboard into the grid.
    // Respects selection, ReadOnly columns, and multiline quoted cells.
    procedure PasteFromClipboard(AAllowBeyondSelection: boolean = False; AConfirmMessage: string = '');

    // Draw text in the grid with highlighting of the found substrings.
    // AVerticalCenter centers the whole block of lines vertically in ARect;
    // AHorizontalCenter centers each line horizontally. Both default to
    // top-left layout that callers relied on before
    procedure DrawHighlightedText(ACanvas: TCanvas; ARect: TRect; Colors: TGridDrawColors; const AText, AFilterText: string;
      AHintText: string = string.Empty; AWordWrap: boolean = False; AShowLineBreaks: boolean = False;
      ABiDiRightToLeft: boolean = False; AVerticalCenter: boolean = False; AHorizontalCenter: boolean = False);

    // Determines whether the specified scrollbar (horizontal or vertical) is actually visible,
    // taking into account the ScrollBars property and content size vs. viewport for auto styles.
    function GetActualScrollBarVisibility(ScrollBarStyle: TScrollStyle): boolean;

    // Helper method for TStringGrid to scroll by wheel delta.
    // WheelDelta is the raw delta from mouse wheel message (usually ±120 per notch).
    // The number of scrolled rows is proportional to the number of notches (WheelDelta / 120).
    procedure ScrollByWheel(WheelDelta: integer);

    // Save the current viewport scroll position for a later restore.
    // Includes the pixel-level scrollbar offsets used by goSmoothScroll
    function SaveScrollState: TGridScrollState;

    // Restore a previously saved scroll position. Pixel offsets are applied
    // after the row/col position, so the viewport lands exactly where it was
    procedure RestoreScrollState(const AState: TGridScrollState);

    // Reset the internal grid state if a selection drag is stuck without a pressed button
    procedure FixStuckSelection(Shift: TShiftState);

    // Apply sorting to the grid and sync the internal sort indicator fields.
    procedure ApplySort(AColumn: integer; AOrder: TSortOrder);

    // Fallback arrow drawn manually when the widgetset does not provide
    // a themed sort indicator (e.g. GTK2 on Linux).
    procedure DrawManualSortArrow(ACanvas: TCanvas; const ARect: TRect; AOrder: TSortOrder);

    // Draw the native sort indicator arrow in the header cell.
    // Uses ThemeServices so the arrow matches the current visual theme.
    procedure DrawSortIndicator(ACanvas: TCanvas; const ARect: TRect; ACol, ASortColumn: integer; AOrder: TSortOrder);

    // Recalculate row heights based on the cell content
    procedure UpdateRowHeights(AWordWrap: boolean; AMaxRowHeight: integer; const AEditorText: string = '';
      AEditorZoom: double = 1; aRow: integer = -1);
  end;

function GridDrawColors(AHighlight, ALineBreak, AHint: TColor; AHintBack: TColor = clNone): TGridDrawColors;

implementation

{%Region -fold TStringGridHelper}

type
  // Helper to access protected members of TStringGrid
  TGridAccess = class(TStringGrid);

procedure TStringGridHelper.PasteFromClipboard(AAllowBeyondSelection: boolean = False; AConfirmMessage: string = '');
var
  TextData: string;
  Stream: TStringStream;
  StartCol, StartRow, MaxRow, MaxCol: integer;
  CustomColIdx: integer;

// ------------------------------------------------------------------
// Embedded TSV parser – mimics the LCL's LoadFromCSVStream behaviour.
// Handles quoted fields, embedded newlines, and doubled quotes.
// Inserts directly into the grid cells.
// ------------------------------------------------------------------
  procedure ParseTSV(AStream: TStream);
  var
    Buffer: ansistring;
    BytesRead, BufLen, BufDelta: longint;
    leadPtr, tailPtr, wordPtr: pchar;
    curWord: string;
    Line: TStringList;
    I: integer;
    ColIdx: integer;

    procedure NotifyLine;
    var
      J: integer;
      CustomColIdx: integer;
    begin
      if Assigned(Line) and (Line.Count > 0) then
      begin
        if StartRow <= MaxRow then
        begin
          for J := 0 to Line.Count - 1 do
          begin
            ColIdx := StartCol + J;
            if (ColIdx >= Self.FixedCols) and (ColIdx < Self.ColCount) and (StartRow >= Self.FixedRows) and
              (StartRow < Self.RowCount) then
            begin
              // Calculate the correct index for the Columns collection
              CustomColIdx := ColIdx - Self.FixedCols;

              if (CustomColIdx >= 0) and (CustomColIdx < Self.Columns.Count) then
                if Self.Columns[CustomColIdx].ReadOnly then
                  Continue;

              Self.Cells[ColIdx, StartRow] := Line[J];
            end;
          end;
          Inc(StartRow);
        end;
        Line.Clear;
      end;
    end;

    procedure StoreWord; inline;
    begin
      if not Assigned(Line) then
        Line := TStringList.Create;
      Line.Add(curWord);
      curWord := '';
    end;

    function SkipSet(const aSet: TSysCharSet): boolean; inline;
    begin
      while (leadPtr < tailPtr) and (leadPtr^ in aSet) do Inc(leadPtr);
      Result := leadPtr < tailPtr;
    end;

    function FindSet(const aSet: TSysCharSet): boolean; inline;
    begin
      while (leadPtr < tailPtr) and (not (leadPtr^ in aSet)) do Inc(leadPtr);
      Result := leadPtr < tailPtr;
    end;

    procedure ProcessEndline; inline;
    begin
      if curWord <> '' then
        StoreWord;
      NotifyLine;
      if leadPtr < tailPtr then
      begin
        if (leadPtr^ = #13) and ((leadPtr + 1)^ = #10) then
          Inc(leadPtr);
        Inc(leadPtr);
        wordPtr := leadPtr;
      end;
    end;

    procedure ProcessQuote;
    var
      endQuote, endField, openQuote: pchar;
      isDelimiter: boolean;
    begin
      openQuote := leadPtr;
      Inc(leadPtr); // skip opening quote
      wordPtr := leadPtr;
      while leadPtr < tailPtr do
      begin
        if not FindSet(['"']) then
          break;
        if (leadPtr + 1)^ = '"' then
        begin
          Inc(leadPtr);
          SetLength(curWord, Length(curWord) + (leadPtr - wordPtr));
          Move(wordPtr^, curWord[Length(curWord) - (leadPtr - wordPtr) + 1], leadPtr - wordPtr);
          Inc(leadPtr);
          wordPtr := leadPtr;
        end
        else
        begin
          // closing quote
          endQuote := leadPtr;
          Inc(leadPtr);
          SkipSet([' ']);
          endField := leadPtr;
          if (leadPtr >= tailPtr) or (leadPtr^ in [#9, #10, #13]) then
          begin
            isDelimiter := (leadPtr < tailPtr) and (leadPtr^ = #9);
            SetLength(curWord, Length(curWord) + (endQuote - wordPtr));
            Move(wordPtr^, curWord[Length(curWord) - (endQuote - wordPtr) + 1], endQuote - wordPtr);
            if isDelimiter then
              StoreWord
            else
            begin
              StoreWord;
              NotifyLine;
            end;
            leadPtr := endField;
            wordPtr := leadPtr;
            Exit;
          end
          else
            Break;
        end;
      end;
      // Closing quote missing or followed by non-delimiter text - treat the whole field literally.
      curWord := '';
      leadPtr := openQuote;
      wordPtr := leadPtr;
      if FindSet([#9, #10, #13]) then
      begin
        SetLength(curWord, Length(curWord) + (leadPtr - wordPtr));
        Move(wordPtr^, curWord[Length(curWord) - (leadPtr - wordPtr) + 1], leadPtr - wordPtr);
        wordPtr := leadPtr;
      end
      else
      begin
        SetLength(curWord, Length(curWord) + (tailPtr - wordPtr));
        Move(wordPtr^, curWord[Length(curWord) - (tailPtr - wordPtr) + 1], tailPtr - wordPtr);
        leadPtr := tailPtr;
        wordPtr := leadPtr;
        StoreWord;
        NotifyLine;
      end;
    end;

  begin
    Buffer := '';
    BufLen := 0;
    I := 1;
    repeat
      BufDelta := 1024 * I;
      SetLength(Buffer, BufLen + BufDelta);
      BytesRead := AStream.Read(Buffer[BufLen + 1], BufDelta);
      Inc(BufLen, BufDelta);
      if I < 10 then I := I shl 1;
    until BytesRead <> BufDelta;
    BufLen := BufLen - BufDelta + BytesRead;
    SetLength(Buffer, BufLen);
    if BufLen = 0 then Exit;

    curWord := '';
    leadPtr := @Buffer[1];
    tailPtr := leadPtr + BufLen;
    wordPtr := leadPtr;
    Line := nil;
    try
      while leadPtr < tailPtr do
      begin
        SkipSet([' ']);
        if leadPtr >= tailPtr then break;
        if leadPtr^ = '"' then
          ProcessQuote
        else if leadPtr^ in [#10, #13] then
          ProcessEndline
        else if leadPtr^ = #9 then
        begin
          StoreWord;
          Inc(leadPtr);
          wordPtr := leadPtr;
        end
        else
        begin
          if FindSet([#9, #10, #13]) then
          begin
            SetLength(curWord, Length(curWord) + (leadPtr - wordPtr));
            Move(wordPtr^, curWord[Length(curWord) - (leadPtr - wordPtr) + 1], leadPtr - wordPtr);
          end
          else
          begin
            // end of buffer without delimiter
            SetLength(curWord, Length(curWord) + (tailPtr - wordPtr));
            Move(wordPtr^, curWord[Length(curWord) - (tailPtr - wordPtr) + 1], tailPtr - wordPtr);
            leadPtr := tailPtr;
            wordPtr := leadPtr;   // <-- prevent double paste
            StoreWord;
            NotifyLine;
            break;
          end;
        end;
      end;
      if wordPtr < tailPtr then
      begin
        // final piece (should not be reached with above fix, but kept for safety)
        SetLength(curWord, Length(curWord) + (tailPtr - wordPtr));
        Move(wordPtr^, curWord[Length(curWord) - (tailPtr - wordPtr) + 1], tailPtr - wordPtr);
        wordPtr := tailPtr;       // <-- prevent double paste
        StoreWord;
        NotifyLine;
      end;
    finally
      Line.Free;
    end;
  end;

begin
  if not Clipboard.HasFormat(CF_TEXT) then Exit;
  TextData := Clipboard.AsText;
  if TextData = '' then Exit;

  // If multi-line text is pasted into a single cell: either store the whole text
  // as one value or ask for confirmation depending on AAllowBeyondSelection
  if ((Pos(#10, TextData) > 0) or (Pos(#13, TextData) > 0)) and (Self.Selection.Top = Self.Selection.Bottom) and
    (Self.Selection.Left = Self.Selection.Right) then
  begin
    if not AAllowBeyondSelection then
    begin
      // Store the entire clipboard content into the selected cell as one value
      StartCol := Self.Col;
      StartRow := Self.Row;
      if (StartCol < Self.FixedCols) or (StartRow < Self.FixedRows) or (StartCol >= Self.ColCount) or
        (StartRow >= Self.RowCount) then Exit;
      CustomColIdx := StartCol - Self.FixedCols;
      if (CustomColIdx >= 0) and (CustomColIdx < Self.Columns.Count) then
        if Self.Columns[CustomColIdx].ReadOnly then Exit;
      Self.Cells[StartCol, StartRow] := TextData;
      Exit;
    end
    else if AConfirmMessage <> '' then
    begin
      if MessageDlg(AConfirmMessage, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
        Exit;
    end;
  end;

  Stream := TStringStream.Create(TextData);
  try
    // Determine the paste area
    if (Self.Selection.Left <> Self.Selection.Right) or (Self.Selection.Top <> Self.Selection.Bottom) then
    begin
      StartCol := Self.Selection.Left;
      StartRow := Self.Selection.Top;
      MaxRow := Self.Selection.Bottom;
      MaxCol := Self.Selection.Right;
    end
    else
    begin
      StartCol := Self.Col;
      StartRow := Self.Row;
      MaxRow := Self.RowCount - 1;
      MaxCol := Self.ColCount - 1;
    end;

    if StartCol < Self.FixedCols then StartCol := Self.FixedCols;
    if StartRow < Self.FixedRows then StartRow := Self.FixedRows;
    if (StartRow > MaxRow) or (StartCol > MaxCol) then Exit;

    ParseTSV(Stream);
  finally
    Stream.Free;
  end;
end;

procedure TStringGridHelper.DrawHighlightedText(ACanvas: TCanvas; ARect: TRect; Colors: TGridDrawColors;
  const AText, AFilterText: string; AHintText: string = string.Empty; AWordWrap: boolean = False;
  AShowLineBreaks: boolean = False; ABiDiRightToLeft: boolean = False; AVerticalCenter: boolean = False;
  AHorizontalCenter: boolean = False);
const
  // Extra lines to build beyond the visible cell extent
  ExtraBuildLines = 2;
type
  TTextRange = record
    StartPos: integer;
    EndPos: integer;
    IsMatch: boolean;
  end;
  PTextRange = ^TTextRange;

  TLineWord = record
    word: string;
    Width: integer;
    IsMatch: boolean;
  end;
var
  TextRanges: TList;
  LineWords: array of TLineWord = ();
  LineStartIndex: integer;
  LineWidth: integer;
  LineCount: integer;
  Flags: cardinal;
  CurrentY: integer;
  LineHeight: integer;
  SavedBrushStyle: TBrushStyle;
  SavedBrushColor: TColor;
  SavedTextColor: TColor;
  SavedHintColor: TColor;
  Range: PTextRange;
  Fragment: string;
  CurrentWord: string;
  WordStart, WordEnd: integer;
  WordWidth: integer;
  TotalGroupWidth: integer;
  I, J: integer;
  IsLineBreak: boolean;
  TempBuf: string;
  TempWidth: integer;
  TempPos: integer;
  CharLen: integer;
  Symbol: string;
  SymbolWidth: integer;

  // Early termination state for texts that do not fit into the cell
  MaxBuildLines: integer;
  WorkCharLimit: integer;
  LinesBuilt: integer;
  CurBuildLineWidth: integer;
  TextTruncated: boolean;
  StopBuilding: boolean;

  // Dedicated variables for the last line's extent (used by the hint)
  LastLineStartX: integer;   // left edge of the last drawn line
  LastLineEndX: integer;     // right edge of the last drawn line
  HintRect: TRect;
  LineStartX, LineEndX: integer;  // still used inside DrawLine for each line

// Build text ranges for highlighting matches within the given text limit
  procedure BuildTextRanges(TextLimit: integer);
  var
    LowerText, LowerFilter: string;
    CurrentPos, MatchPos: integer;
    Range: PTextRange;
  begin
    if (TextLimit <= 0) or (Length(AText) = 0) then
      Exit;

    if TextLimit > Length(AText) then
      TextLimit := Length(AText);

    // Avoid splitting a UTF-8 code point, which would break UTF8LowerCase
    if (TextLimit > 0) and (TextLimit < Length(AText)) then
    begin
      while (TextLimit > 0) and (Ord(AText[TextLimit + 1]) >= $80) and (Ord(AText[TextLimit + 1]) <= $BF) do
        Dec(TextLimit);
    end;

    if AFilterText = '' then
    begin
      New(Range);
      Range^.StartPos := 1;
      Range^.EndPos := TextLimit;
      Range^.IsMatch := False;
      TextRanges.Add(Range);
      Exit;
    end;

    LowerText := UTF8LowerCase(Copy(AText, 1, TextLimit));
    LowerFilter := UTF8LowerCase(AFilterText);
    CurrentPos := 1;

    while CurrentPos <= TextLimit do
    begin
      MatchPos := Pos(LowerFilter, LowerText, CurrentPos);

      if (MatchPos = 0) or (MatchPos + Length(AFilterText) - 1 > TextLimit) then
      begin
        if CurrentPos <= TextLimit then
        begin
          New(Range);
          Range^.StartPos := CurrentPos;
          Range^.EndPos := TextLimit;
          Range^.IsMatch := False;
          TextRanges.Add(Range);
        end;
        Break;
      end
      else
      begin
        if MatchPos > CurrentPos then
        begin
          New(Range);
          Range^.StartPos := CurrentPos;
          Range^.EndPos := MatchPos - 1;
          Range^.IsMatch := False;
          TextRanges.Add(Range);
        end;

        New(Range);
        Range^.StartPos := MatchPos;
        Range^.EndPos := MatchPos + Length(AFilterText) - 1;
        Range^.IsMatch := True;
        TextRanges.Add(Range);

        CurrentPos := MatchPos + Length(AFilterText);
      end;
    end;
  end;

  // Update the approximate line counter after adding a word
  procedure TrackBuiltWord(W: integer; AIsLineBreak: boolean);
  begin
    if AIsLineBreak then
    begin
      Inc(LinesBuilt);
      CurBuildLineWidth := 0;
    end
    else if AWordWrap and (CurBuildLineWidth > 0) and (CurBuildLineWidth + W > ARect.Width) then
    begin
      Inc(LinesBuilt);
      CurBuildLineWidth := W;
    end
    else
      CurBuildLineWidth := CurBuildLineWidth + W;
  end;

  // Draw a complete line (used for both word‑wrap and explicit‑break lines)
  procedure DrawLine(LineStart, LineEnd: integer; Y: integer; AIsLineBreakEnd: boolean = False);
  var
    J, X: integer;
    DrawRect: TRect;
    TotalLineWidth: integer;
    FontColor: TColor;
  begin
    // Guard against an empty range, which happens when the text starts with a line break
    if LineStart > LineEnd then
    begin
      if ABiDiRightToLeft then
        X := ARect.Right
      else
        X := ARect.Left;
      LineStartX := X;
      if AIsLineBreakEnd and AShowLineBreaks then
      begin
        ACanvas.Font.Color := Colors.LineBreak.InvertColor(ACanvas.Brush.Color);
        ACanvas.TextOut(X, Y, '\n');
        LineEndX := X + ACanvas.TextWidth('\n');
        ACanvas.Font.Color := SavedTextColor;
      end
      else
        LineEndX := X;
      if LineEnd = High(LineWords) then
      begin
        LastLineStartX := LineStartX;
        LastLineEndX := LineEndX;
      end;
      Exit;
    end;

    LineWords[LineEnd].word := TrimRight(LineWords[LineEnd].word);
    LineWords[LineEnd].Width := ACanvas.TextWidth(LineWords[LineEnd].word);
    LineWords[LineStart].word := TrimLeft(LineWords[LineStart].word);
    LineWords[LineStart].Width := ACanvas.TextWidth(LineWords[LineStart].word);

    TotalLineWidth := 0;
    for J := LineStart to LineEnd do
      TotalLineWidth := TotalLineWidth + LineWords[J].Width;

    // Horizontal centering places each line symmetrically in the cell; it
    // overrides the base alignment when there is free space, and the clamp
    // below keeps the line inside ARect when the text does not fit
    if AHorizontalCenter then
      X := ARect.Left + (ARect.Width - TotalLineWidth) div 2
    else if ABiDiRightToLeft then
      X := ARect.Right - TotalLineWidth
    else
      X := ARect.Left;

    if X < ARect.Left then X := ARect.Left;
    if X + TotalLineWidth > ARect.Right then
    begin
      TotalLineWidth := ARect.Right - X;
      if ABiDiRightToLeft then
        X := ARect.Right - TotalLineWidth;
    end;

    LineStartX := X;
    LineEndX := X + TotalLineWidth;

    if ABiDiRightToLeft then
    begin
      // Draw RTL: start from the right edge and move left, iterating forwards
      X := LineEndX;
      for J := LineStart to LineEnd do
      begin
        if (X - LineWords[J].Width < ARect.Left) then
          Break;

        FontColor := ACanvas.Font.Color;
        DrawRect := Rect(X - LineWords[J].Width, Y, X, Y + LineHeight);
        if LineWords[J].IsMatch then
        begin
          ACanvas.Font.Color := FontColor.InvertColor(Colors.Highlight);
          ACanvas.Brush.Style := bsSolid;
          ACanvas.Brush.Color := Colors.Highlight;
          ACanvas.FillRect(DrawRect);
        end
        else
          ACanvas.Brush.Style := bsClear;

        Flags := DT_NOPREFIX or longword(DT_RIGHT) or longword(DT_RTLREADING);
        if AWordWrap then
          Flags := Flags or DT_WORDBREAK;
        DrawText(ACanvas.handle, PChar(LineWords[J].word), Length(LineWords[J].word), DrawRect, Flags);
        X := X - LineWords[J].Width;
        ACanvas.Font.Color := FontColor;
      end;
    end
    else
    begin
      // Draw LTR: start from the left edge and move right
      X := LineStartX;
      for J := LineStart to LineEnd do
      begin
        if (X + LineWords[J].Width > ARect.Right) then
          Break;

        FontColor := ACanvas.Font.Color;
        DrawRect := Rect(X, Y, X + LineWords[J].Width, Y + LineHeight);
        if LineWords[J].IsMatch then
        begin
          ACanvas.Font.Color := FontColor.InvertColor(Colors.Highlight);
          ACanvas.Brush.Style := bsSolid;
          ACanvas.Brush.Color := Colors.Highlight;
          ACanvas.FillRect(DrawRect);
        end
        else
          ACanvas.Brush.Style := bsClear;

        Flags := DT_NOPREFIX or longword(DT_LEFT);
        if AWordWrap then
          Flags := Flags or DT_WORDBREAK;
        DrawText(ACanvas.handle, PChar(LineWords[J].word), Length(LineWords[J].word), DrawRect, Flags);
        X := X + LineWords[J].Width;
        ACanvas.Font.Color := FontColor;
      end;
    end;

    if AIsLineBreakEnd and AShowLineBreaks then
    begin
      ACanvas.Font.Color := Colors.LineBreak.InvertColor(ACanvas.Brush.Color);
      if ABiDiRightToLeft then
      begin
        ACanvas.TextOut(X - ACanvas.TextWidth('\n'), Y, '\n');
        LineStartX := X - ACanvas.TextWidth('\n');
        X := LineStartX;
      end
      else
      begin
        ACanvas.TextOut(X, Y, '\n');
        LineEndX := X + ACanvas.TextWidth('\n');
        X := LineEndX;
      end;
      ACanvas.Font.Color := SavedTextColor;
    end
    else
    begin
      if ABiDiRightToLeft then
        LineStartX := X
      else
        LineEndX := X;
    end;

    // If this is the very last line, remember its extent for the hint
    if LineEnd = High(LineWords) then
    begin
      LastLineStartX := LineStartX;
      LastLineEndX := LineEndX;
    end;
  end;

begin
  TextRanges := TList.Create;
  try
    SavedBrushStyle := ACanvas.Brush.Style;
    SavedBrushColor := ACanvas.Brush.Color;
    SavedTextColor := ACanvas.Font.Color;
    if Colors.HintBack = clNone then
      SavedHintColor := Colors.Hint.InvertColor(SavedBrushColor)
    else
      SavedHintColor := Colors.Hint;

    TextTruncated := False;
    StopBuilding := False;
    LinesBuilt := 1;
    CurBuildLineWidth := 0;
    LastLineStartX := ARect.Left;
    LastLineEndX := ARect.Left;

    try
      // Compute cell capacity and a rough character limit before scanning text
      LineHeight := ACanvas.TextHeight('Wg');
      if LineHeight <= 0 then
        LineHeight := 1;

      MaxBuildLines := ARect.Height div LineHeight + ExtraBuildLines;
      if MaxBuildLines < 1 then
        MaxBuildLines := 1;

      // Over-estimate of how many chars can fit; the 2x margin covers narrow glyphs
      WorkCharLimit := (ARect.Width div 3 + 1) * MaxBuildLines * 2 + 128;
      if WorkCharLimit < 1024 then
        WorkCharLimit := 1024;
      if WorkCharLimit > Length(AText) then
        WorkCharLimit := Length(AText);

      BuildTextRanges(WorkCharLimit);

      if TextRanges.Count = 0 then
      begin
        if AHintText <> '' then
        begin
          HintRect := ARect;
          ACanvas.Font.Color := SavedHintColor;
          if Colors.HintBack = clNone then
            ACanvas.Brush.Style := bsClear
          else
          begin
            ACanvas.Brush.Style := bsSolid;
            ACanvas.Brush.Color := Colors.HintBack;
          end;
          Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
          if ABiDiRightToLeft then
            Flags := Flags or DT_LEFT
          else
            Flags := Flags or DT_RIGHT;
          DrawText(ACanvas.Handle, PChar(AHintText), Length(AHintText), HintRect, Flags);
        end;
        Exit;
      end;

      // Build the word list with their widths and match status
      SetLength(LineWords, 0);
      for I := 0 to TextRanges.Count - 1 do
      begin
        if LinesBuilt > MaxBuildLines then
        begin
          TextTruncated := True;
          Break;
        end;

        Range := PTextRange(TextRanges[I]);
        Fragment := Copy(AText, Range^.StartPos, Range^.EndPos - Range^.StartPos + 1);

        WordStart := 1;
        while WordStart <= Length(Fragment) do
        begin
          WordEnd := WordStart;

          if Fragment[WordStart] = ' ' then
          begin
            while (WordEnd < Length(Fragment)) and (Fragment[WordEnd + 1] = ' ') do
              Inc(WordEnd);
          end
          else if (Fragment[WordStart] = #10) or (Fragment[WordStart] = #13) then
          begin
            if (Fragment[WordStart] = #13) and (WordEnd < Length(Fragment)) and (Fragment[WordEnd + 1] = #10) then
              Inc(WordEnd);
          end
          else
          begin
            while (WordEnd < Length(Fragment)) and (Fragment[WordEnd + 1] <> ' ') and (Fragment[WordEnd + 1] <> #10) and
              (Fragment[WordEnd + 1] <> #13) do
              Inc(WordEnd);
          end;

          CurrentWord := Copy(Fragment, WordStart, WordEnd - WordStart + 1);

          if (Fragment[WordStart] = #10) or (Fragment[WordStart] = #13) then
            WordWidth := 0
          else
            WordWidth := ACanvas.TextWidth(CurrentWord);

          // Split long words without spaces into smaller chunks if word wrap is enabled
          if AWordWrap and (WordWidth > ARect.Width) and (Fragment[WordStart] <> ' ') and (Fragment[WordStart] <> #10) and
            (Fragment[WordStart] <> #13) then
          begin
            TempBuf := '';
            TempWidth := 0;
            TempPos := 1;
            while TempPos <= Length(CurrentWord) do
            begin
              {$NOTES OFF}
              CharLen := UTF8CodepointSize(@CurrentWord[TempPos]);
              {$NOTES ON}
              Symbol := Copy(CurrentWord, TempPos, CharLen);
              SymbolWidth := ACanvas.TextWidth(Symbol);

              if (TempBuf <> '') and (TempWidth + SymbolWidth > ARect.Width) then
              begin
                SetLength(LineWords, Length(LineWords) + 1);
                LineWords[High(LineWords)].word := TempBuf;
                LineWords[High(LineWords)].Width := TempWidth;
                LineWords[High(LineWords)].IsMatch := Range^.IsMatch;
                TrackBuiltWord(TempWidth, False);
                TempBuf := '';
                TempWidth := 0;
                if LinesBuilt > MaxBuildLines then
                begin
                  StopBuilding := True;
                  Break;
                end;
              end;

              TempBuf := TempBuf + Symbol;
              TempWidth := TempWidth + SymbolWidth;
              Inc(TempPos, CharLen);
            end;

            if StopBuilding then
            begin
              TextTruncated := True;
              Break;
            end;

            if TempBuf <> '' then
            begin
              SetLength(LineWords, Length(LineWords) + 1);
              LineWords[High(LineWords)].word := TempBuf;
              LineWords[High(LineWords)].Width := TempWidth;
              LineWords[High(LineWords)].IsMatch := Range^.IsMatch;
              TrackBuiltWord(TempWidth, False);
            end;
          end
          else
          begin
            SetLength(LineWords, Length(LineWords) + 1);
            LineWords[High(LineWords)].word := CurrentWord;
            LineWords[High(LineWords)].Width := WordWidth;
            LineWords[High(LineWords)].IsMatch := Range^.IsMatch;
            TrackBuiltWord(WordWidth, (Fragment[WordStart] = #10) or (Fragment[WordStart] = #13));
          end;

          if LinesBuilt > MaxBuildLines then
          begin
            StopBuilding := True;
            TextTruncated := True;
            Break;
          end;

          WordStart := WordEnd + 1;
        end;

        if StopBuilding then
          Break;
      end;

      if Length(LineWords) = 0 then
      begin
        if AHintText <> '' then
        begin
          HintRect := ARect;
          ACanvas.Font.Color := SavedHintColor;
          if Colors.HintBack = clNone then
            ACanvas.Brush.Style := bsClear
          else
          begin
            ACanvas.Brush.Style := bsSolid;
            ACanvas.Brush.Color := Colors.HintBack;
          end;
          Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
          if ABiDiRightToLeft then
            Flags := Flags or DT_LEFT
          else
            Flags := Flags or DT_RIGHT;
          DrawText(ACanvas.Handle, PChar(AHintText), Length(AHintText), HintRect, Flags);
        end;
        Exit;
      end;

      LineStartIndex := 0;
      LineWidth := 0;

      // Vertical centering needs a pre-pass to know how many lines the text
      // will occupy; skip it when the text is truncated because overflow
      // already falls back to top alignment
      if AVerticalCenter and not TextTruncated then
      begin
        LineCount := 1;
        for I := 0 to High(LineWords) do
        begin
          WordWidth := LineWords[I].Width;
          TotalGroupWidth := WordWidth;

          for J := I + 1 to High(LineWords) do
          begin
            if (LineWords[J].word = ' ') or (LineWords[J].word = #10) or (LineWords[J].word = #13) or
              (LineWords[J].word = #13#10) then
              Break;
            TotalGroupWidth := TotalGroupWidth + LineWords[J].Width;
          end;

          IsLineBreak := (LineWords[I].word = #10) or (LineWords[I].word = #13) or (LineWords[I].word = #13#10);

          if ((AWordWrap and (LineWidth > 0) and (LineWidth + TotalGroupWidth > ARect.Width)) or IsLineBreak) then
          begin
            Inc(LineCount);
            LineWidth := WordWidth;
          end
          else
            LineWidth := LineWidth + WordWidth;
        end;

        // Content fills the cell: fall back to top alignment
        if LineCount * LineHeight < ARect.Height then
          CurrentY := ARect.Top + (ARect.Height - LineCount * LineHeight) div 2
        else
          CurrentY := ARect.Top;
      end
      else
        CurrentY := ARect.Top;

      LineWidth := 0;

      for I := 0 to High(LineWords) do
      begin
        WordWidth := LineWords[I].Width;
        TotalGroupWidth := WordWidth;

        for J := I + 1 to High(LineWords) do
        begin
          if (LineWords[J].word = ' ') or (LineWords[J].word = #10) or (LineWords[J].word = #13) or
            (LineWords[J].word = #13#10) then
            Break;
          TotalGroupWidth := TotalGroupWidth + LineWords[J].Width;
        end;

        IsLineBreak := (LineWords[I].word = #10) or (LineWords[I].word = #13) or (LineWords[I].word = #13#10);

        // Width-based break only when AWordWrap is True
        if ((AWordWrap and (LineWidth > 0) and (LineWidth + TotalGroupWidth > ARect.Width)) or IsLineBreak) then
        begin
          DrawLine(LineStartIndex, I - 1, CurrentY, IsLineBreak);
          CurrentY := CurrentY + LineHeight;
          if CurrentY + LineHeight > ARect.Bottom then
            Exit;
          LineStartIndex := I;
          LineWidth := WordWidth;
        end
        else
          LineWidth := LineWidth + WordWidth;
      end;

      // Draw the last line (sets LastLineStartX / LastLineEndX)
      if LineStartIndex <= High(LineWords) then
        DrawLine(LineStartIndex, High(LineWords), CurrentY);

      // Draw hint beside the **last** line only
      if AHintText <> '' then
      begin
        if ABiDiRightToLeft then
        begin
          // Free space is from the left cell edge to the start of the last line
          if LastLineStartX > ARect.Left then
            HintRect := Rect(ARect.Left, CurrentY, LastLineStartX, CurrentY + LineHeight)
          else
            HintRect := Rect(ARect.Left, CurrentY, ARect.Left, CurrentY + LineHeight);
        end
        else
        begin
          // Free space is from the end of the last line to the right cell edge
          if LastLineEndX < ARect.Right then
            HintRect := Rect(LastLineEndX, CurrentY, ARect.Right, CurrentY + LineHeight)
          else
            HintRect := Rect(ARect.Right, CurrentY, ARect.Right, CurrentY + LineHeight);
        end;

        if (HintRect.Right > HintRect.Left) and (HintRect.Bottom > HintRect.Top) then
        begin
          ACanvas.Font.Color := SavedHintColor;
          if Colors.HintBack = clNone then
            ACanvas.Brush.Style := bsClear
          else
          begin
            ACanvas.Brush.Style := bsSolid;
            ACanvas.Brush.Color := Colors.HintBack;
          end;
          Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
          if ABiDiRightToLeft then
            Flags := Flags or DT_LEFT
          else
            Flags := Flags or DT_RIGHT;
          DrawText(ACanvas.Handle, PChar(AHintText), Length(AHintText), HintRect, Flags);
        end;
      end;

    finally
      ACanvas.Brush.Style := SavedBrushStyle;
      ACanvas.Brush.Color := SavedBrushColor;
      ACanvas.Font.Color := SavedTextColor;
    end;

  finally
    for I := 0 to TextRanges.Count - 1 do
      Dispose(PTextRange(TextRanges[I]));
    TextRanges.Free;
  end;
end;

function TStringGridHelper.GetActualScrollBarVisibility(ScrollBarStyle: TScrollStyle): boolean;
var
  ContentWidth, ContentHeight: integer;
  ViewportWidth, ViewportHeight: integer;
  i: integer;
begin
  Result := False;

  if not (ScrollBarStyle in [ssHorizontal, ssVertical]) then
    Exit(False);

  // Calculate content dimensions
  ContentWidth := 0;
  ContentHeight := 0;

  for i := Self.FixedCols to Self.ColCount - 1 do
    Inc(ContentWidth, Self.ColWidths[i]);

  for i := Self.FixedRows to Self.RowCount - 1 do
    Inc(ContentHeight, Self.RowHeights[i]);

  // Calculate viewport dimensions
  ViewportWidth := Self.ClientWidth;
  ViewportHeight := Self.ClientHeight;

  for i := 0 to Self.FixedCols - 1 do
    Dec(ViewportWidth, Self.ColWidths[i]);

  for i := 0 to Self.FixedRows - 1 do
    Dec(ViewportHeight, Self.RowHeights[i]);

  // Account for grid lines
  if Self.GridLineWidth > 0 then
  begin
    // Subtract only lines between scrollable cells
    // Fixed lines don't affect scrolling area
    Dec(ViewportWidth, (Self.ColCount - Self.FixedCols - 1) * Self.GridLineWidth);
    Dec(ViewportHeight, (Self.RowCount - Self.FixedRows - 1) * Self.GridLineWidth);
  end;

  ViewportWidth := Max(ViewportWidth, 0);
  ViewportHeight := Max(ViewportHeight, 0);
  Inc(ViewportWidth, 5);
  Inc(ViewportHeight, 14);

  case ScrollBarStyle of
    ssHorizontal:
    begin
      if not (Self.ScrollBars in [ssHorizontal, ssBoth, ssAutoHorizontal, ssAutoBoth]) then
        Exit(False);

      // For auto styles: show only if content exceeds viewport
      // For non-auto styles: always show if enabled
      if Self.ScrollBars in [ssAutoHorizontal, ssAutoBoth] then
        Result := (ContentWidth > ViewportWidth)
      else
        Result := (Self.ScrollBars in [ssHorizontal, ssBoth]);
    end;

    ssVertical:
    begin
      if not (Self.ScrollBars in [ssVertical, ssBoth, ssAutoVertical, ssAutoBoth]) then
        Exit(False);

      if Self.ScrollBars in [ssAutoVertical, ssAutoBoth] then
        Result := (ContentHeight > ViewportHeight)
      else
        Result := (Self.ScrollBars in [ssVertical, ssBoth]);
    end;
  end;
end;

procedure TStringGridHelper.ScrollByWheel(WheelDelta: integer);
const
  LinesPerNotch = 3; // how many rows to scroll for one standard wheel notch (120 units)
var
  Notches: integer;
  NewTopRow: integer;
begin
  // Convert wheel delta to number of standard notches (positive = scroll up).
  // Integer division truncates, so small deltas (<120) are ignored.
  Notches := WheelDelta div 120;

  // Calculate new top row: scrolling up (positive notches) decreases TopRow.
  NewTopRow := Self.TopRow - Notches * LinesPerNotch;

  // Clamp NewTopRow to valid range.
  // TopRow counts from FixedRows+1 (after fixed rows) up to the last possible first visible row.
  if NewTopRow < Self.FixedRows + 1 then
    NewTopRow := Self.FixedRows + 1;
  if NewTopRow > Self.RowCount - Self.VisibleRowCount + 1 + Self.FixedRows then
    NewTopRow := Self.RowCount - Self.VisibleRowCount + 1 + Self.FixedRows;

  // Apply the new top row. This updates scrollbars and repaints automatically.
  Self.TopRow := NewTopRow;
end;

function TStringGridHelper.SaveScrollState: TGridScrollState;
begin
  Result.LeftCol := Self.LeftCol;
  Result.TopRow := Self.TopRow;
  Result.HorzPixel := TGridAccess(Pointer(Self)).GetScrollBarPosition(SB_HORZ);
  Result.VertPixel := TGridAccess(Pointer(Self)).GetScrollBarPosition(SB_VERT);
end;

procedure TStringGridHelper.RestoreScrollState(const AState: TGridScrollState);
var
  Msg: TLMHScroll;
begin
  // Snap the viewport to the recorded row/col first, this also updates
  // the scrollbar ranges before the pixel offsets are applied
  Self.LeftCol := AState.LeftCol;
  Self.TopRow := AState.TopRow;

  // goSmoothScroll keeps a pixel offset on top of the row/col position;
  // when the option is off the offsets are zero and this is a no-op
  if goSmoothScroll in Self.Options then
  begin
    if (AState.HorzPixel > 0) and Self.HandleAllocated then
    begin
      Msg.Msg := LM_HSCROLL;
      Msg.ScrollCode := SB_THUMBPOSITION;
      Msg.Pos := AState.HorzPixel;
      Msg.Result := 0;
      Self.Dispatch(Msg);
    end;
    if (AState.VertPixel > 0) and Self.HandleAllocated then
    begin
      Msg.Msg := LM_VSCROLL;
      Msg.ScrollCode := SB_THUMBPOSITION;
      Msg.Pos := AState.VertPixel;
      Msg.Result := 0;
      Self.Dispatch(Msg);
    end;
  end;
end;

procedure TStringGridHelper.FixStuckSelection(Shift: TShiftState);
begin
  // If the grid thinks a drag is in progress but no button is actually held, cancel it
  if (TGridAccess(Pointer(Self)).fGridState = gsSelecting) and not (ssLeft in Shift) then
  begin
    TGridAccess(Pointer(Self)).fGridState := gsNormal;
    TGridAccess(Pointer(Self)).SelectActive := False;
    LCLIntf.SetCapture(0);
  end;
end;

procedure TStringGridHelper.ApplySort(AColumn: integer; AOrder: TSortOrder);
begin
  if (AColumn >= 0) and (RowCount > FixedRows) then
  begin
    SortColRow(True, AColumn, FixedRows, RowCount - 1);
    TGridAccess(Pointer(Self)).SortOrder := AOrder;
  end
  else
  begin
    TGridAccess(Pointer(Self)).SortOrder := soAscending;
  end;
  // Hide the built-in sort arrow - the owner draws its own via DrawSortIndicator
  HideSortArrow;
  Invalidate;
end;

procedure TStringGridHelper.DrawManualSortArrow(ACanvas: TCanvas; const ARect: TRect; AOrder: TSortOrder);
var
  ArrowSize, X, Y: integer;
  Pts: array[0..2] of TPoint;
begin
  ArrowSize := 8;
  X := ARect.Right - ArrowSize - 6;
  Y := (ARect.Top + ARect.Bottom) div 2;

  if AOrder = soAscending then
  begin
    // Triangle pointing up
    Pts[0] := Point(X, Y + ArrowSize div 2);
    Pts[1] := Point(X + ArrowSize, Y + ArrowSize div 2);
    Pts[2] := Point(X + ArrowSize div 2, Y - ArrowSize div 2);
  end
  else
  begin
    // Triangle pointing down
    Pts[0] := Point(X, Y - ArrowSize div 2);
    Pts[1] := Point(X + ArrowSize, Y - ArrowSize div 2);
    Pts[2] := Point(X + ArrowSize div 2, Y + ArrowSize div 2);
  end;

  // Use the theme's text color so the arrow is visible in both light and dark themes
  ACanvas.Brush.Color := clWindowText;
  ACanvas.Pen.Color := clWindowText;
  ACanvas.Polygon(Pts);
end;

procedure TStringGridHelper.DrawSortIndicator(ACanvas: TCanvas; const ARect: TRect; ACol, ASortColumn: integer; AOrder: TSortOrder);
{$IFDEF MSWINDOWS}
var
  Details: TThemedElementDetails;
  ArrowSize: TSize;
  ArrowRect: TRect;
{$ENDIF}
begin
  if ACol <> ASortColumn then
    Exit;

  {$IFDEF MSWINDOWS}
  if AOrder = soAscending then
    Details := ThemeServices.GetElementDetails(thHeaderSortArrowSortedUp)
  else
    Details := ThemeServices.GetElementDetails(thHeaderSortArrowSortedDown);

  ArrowSize := ThemeServices.GetDetailSizeForPPI(Details, Screen.PixelsPerInch);

  // If the theme does not provide a usable arrow, fall back to manual drawing
  if (ArrowSize.cx <= 0) or (ArrowSize.cy <= 0) then
  begin
    DrawManualSortArrow(ACanvas, ARect, AOrder);
    Exit;
  end;

  ArrowRect.Right := ARect.Right - 2;
  ArrowRect.Left := ArrowRect.Right - ArrowSize.cx;
  ArrowRect.Top := ARect.Top + (ARect.Height - ArrowSize.cy) div 2;
  ArrowRect.Bottom := ArrowRect.Top + ArrowSize.cy;

  ThemeServices.DrawElement(ACanvas.Handle, Details, ArrowRect);
  {$ELSE}
  // Non-Windows widgetsets (GTK2, Qt, Cocoa) do not reliably render the
  // themed sort arrow, so always draw a manual one there.
  DrawManualSortArrow(ACanvas, ARect, AOrder);
  {$ENDIF}
end;

procedure TStringGridHelper.UpdateRowHeights(AWordWrap: boolean; AMaxRowHeight: integer; const AEditorText: string = '';
  AEditorZoom: double = 1; aRow: integer = -1);
var
  Row: integer = 0;
  Col: integer = 0;
  R: TRect = (Left: 0; Top: 0; Right: 0; Bottom: 0);
  H: integer = 0;
  MaxH: integer = 0;
  ColTextWidth: integer = 0;
  SavedFont: TFont = nil;
  StartRow: integer = 0;
  EndRow: integer = 0;
  Flags: cardinal = 0;
  CellText: string = '';
  IsEditorCell: boolean = False;
  LogicalWidth: integer = 0;
  SingleLineHeight: integer = 0;
  EmptyTextHeight: integer = 0;
  Padding: integer = 0;
  InnerGap: integer = 0;
  MinCellWidth: integer = 0;
  HScrollHeight: integer = 0;
  CanvasHandle: HDC = 0;
  HasLineBreak: boolean = False;
  MaxLines: integer = 0;
  MinCharWidth: integer = 0;
  PrefixLen: integer = 0;
  PrefixR: TRect = (Left: 0; Top: 0; Right: 0; Bottom: 0);
begin
  // Ensure the grid widget is alive and has a valid canvas handle
  Self.HandleNeeded;

  // Guard against a zero or negative zoom factor
  if AEditorZoom <= 0 then
    AEditorZoom := 1;

  SavedFont := TFont.Create;
  try
    SavedFont.Assign(Self.Canvas.Font);
    Self.Canvas.Font.Assign(Self.Font);

    // Determine which rows to process
    if (aRow >= Self.FixedRows) and (aRow < Self.RowCount) then
    begin
      StartRow := aRow;
      EndRow := aRow;
    end
    else
    begin
      StartRow := Self.FixedRows;
      EndRow := Self.RowCount - 1;
    end;

    // Hoist loop-invariant lookups out of the inner cell loop
    CanvasHandle := Self.Canvas.Handle;
    Padding := Self.Scale96ToForm(8);
    InnerGap := Self.Scale96ToForm(4);
    MinCellWidth := Self.Scale96ToForm(10);
    HScrollHeight := GetSystemMetrics(SM_CYHSCROLL);

    // Measure constant heights once so single-line cells can skip DrawText
    R := Rect(0, 0, 32767, 0);
    DrawText(CanvasHandle, PChar('Wg'), 2, R, DT_CALCRECT);
    SingleLineHeight := R.Bottom - R.Top;

    R := Rect(0, 0, 32767, 0);
    DrawText(CanvasHandle, PChar(''), 0, R, DT_CALCRECT);
    EmptyTextHeight := R.Bottom - R.Top;

    // Estimate how many text lines fit into AMaxRowHeight; a longer prefix
    // cannot shrink the resulting row below AMaxRowHeight, so it can be
    // clamped without measuring the whole (potentially huge) cell text
    MaxLines := (AMaxRowHeight - Padding) div SingleLineHeight;
    if MaxLines < 1 then
      MaxLines := 1;

    // Use the narrowest glyph as a lower bound for the character width;
    // CharsPerLine is then overestimated, which makes PrefixLen safely long
    MinCharWidth := Self.Canvas.TextWidth('i');
    if MinCharWidth < 1 then
      MinCharWidth := 1;

    // Suppress per-row repaints and scrollbar updates while heights change
    Self.BeginUpdate;
    try
      for Row := StartRow to EndRow do
      begin
        MaxH := Self.DefaultRowHeight;

        for Col := 0 to Self.ColCount - 1 do
        begin
          // Calculate usable text width inside the cell
          ColTextWidth := Self.ColWidths[Col] - 2 * Self.GridLineWidth - InnerGap;
          if ColTextWidth < MinCellWidth then
            Continue;

          // Use the live editor text for the cell being edited, otherwise
          // fall back to the committed cell value, so both paths measure
          // through the same DrawText call below
          IsEditorCell := Self.EditorMode and (Col = Self.Col) and (Row = Self.Row);
          if IsEditorCell then
            CellText := AEditorText
          else
            CellText := Self.Cells[Col, Row];

          {$IFDEF UNIX}
          CellText := StringReplace(CellText, sLineBreak, sLineBreak + ' ', [rfReplaceAll]);
          {$ENDIF}

          // Single-line cells without wrapping always produce a fixed height,
          // so the expensive DrawText call can be skipped for them
          if not AWordWrap then
          begin
            HasLineBreak := (Pos(#13, CellText) > 0) or (Pos(#10, CellText) > 0);
            if not HasLineBreak then
            begin
              if CellText = '' then
                H := EmptyTextHeight
              else
                H := SingleLineHeight;

              // Scale the logical editor height back to physical pixels
              if IsEditorCell then
                H := Ceil(H * AEditorZoom);

              H := H + Padding;

              // Reserve room for the horizontal scrollbar the editor shows when
              // wrapping is disabled, so the editor never clips its own content
              if IsEditorCell then
                H := H + HScrollHeight;

              if H > MaxH then
                MaxH := H;
              Continue;
            end;
          end;

          // Long committed text that cannot fit even in AMaxRowHeight: measure
          // only a prefix guaranteed to overflow, then clamp to AMaxRowHeight.
          // The prefix is computed in bytes with a 2x factor so that multibyte
          // UTF-8 text still spans enough source lines; overestimating the
          // prefix is safe because a longer prefix cannot yield a smaller row
          if not IsEditorCell then
          begin
            PrefixLen := 2 * (MaxLines + 1) * (ColTextWidth div MinCharWidth);
            if (PrefixLen > 0) and (PrefixLen < Length(CellText)) then
            begin
              PrefixR := Rect(0, 0, ColTextWidth, 0);
              if AWordWrap then
                DrawText(CanvasHandle, PChar(CellText), PrefixLen, PrefixR, DT_WORDBREAK or DT_CALCRECT)
              else
                DrawText(CanvasHandle, PChar(CellText), PrefixLen, PrefixR, DT_CALCRECT);

              if PrefixR.Bottom - PrefixR.Top + Padding >= AMaxRowHeight then
              begin
                // Even a truncated prefix overflows; the whole text cannot
                // fit, so set the cap directly and move on to the next row
                MaxH := AMaxRowHeight;
                Break;
              end;
            end;
          end;

          // Editor content is measured in the editor's logical 1x space and
          // then scaled back by AEditorZoom, so a non-default ZoomFactor keeps
          // the row tall enough for the enlarged text
          if IsEditorCell then
          begin
            if AWordWrap then
            begin
              LogicalWidth := Round((ColTextWidth - GetSystemMetrics(SM_CXVSCROLL)) / AEditorZoom);
              if LogicalWidth < 10 then
                LogicalWidth := ColTextWidth;
              R := Rect(0, 0, LogicalWidth, 0);
            end
            else
              R := Rect(0, 0, 32767, 0);
          end
          else
            R := Rect(0, 0, ColTextWidth, 0);

          if AWordWrap then
            Flags := DT_WORDBREAK or DT_CALCRECT
          else
            Flags := DT_CALCRECT;

          DrawText(CanvasHandle,
            PChar(CellText),
            Length(CellText),
            R,
            Flags);

          H := R.Bottom - R.Top;

          // Scale the logical editor height back to physical pixels
          if IsEditorCell then
            H := Ceil(H * AEditorZoom);

          H := H + Padding;   // vertical padding

          // Reserve room for the horizontal scrollbar the editor shows when
          // wrapping is disabled, so the editor never clips its own content
          if IsEditorCell and not AWordWrap then
            H := H + HScrollHeight;

          if H > MaxH then
            MaxH := H;
        end;

        // Clamp the row height so it never exceeds the grid visible area
        if MaxH > AMaxRowHeight then
          MaxH := AMaxRowHeight;

        // Skip redundant updates that would trigger extra invalidation work
        if Self.RowHeights[Row] <> MaxH then
          Self.RowHeights[Row] := MaxH;
      end;
    finally
      Self.EndUpdate;
    end;

  finally
    Self.Canvas.Font.Assign(SavedFont);
    SavedFont.Free;
  end;
end;

{%EndRegion}

{%Region -fold TGridDrawColors}

function GridDrawColors(AHighlight, ALineBreak, AHint: TColor; AHintBack: TColor = clNone): TGridDrawColors;
begin
  Result.Highlight := AHighlight;
  Result.LineBreak := ALineBreak;
  Result.Hint := AHint;
  Result.HintBack := AHintBack;
end;

{%EndRegion}

end.
