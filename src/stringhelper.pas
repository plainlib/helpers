//-----------------------------------------------------------------------------------
//  Helpers Package © 2026 by Alexander Tverskoy
//  Licensed under the MIT License
//  You may obtain a copy of the License at https://opensource.org/licenses/MIT
//-----------------------------------------------------------------------------------

unit StringHelper;

{$mode objfpc}{$H+}
{$codepage utf8}
{$modeswitch typehelpers}

interface

uses
  Forms,
  Controls,
  SysUtils,
  StrUtils,
  Classes,
  Graphics,
  LCLIntf,
  HTTPDefs,
  RegExpr,
  LazUTF8,
  fpjson;

const
  SpaceChar = ' ';
  TabChar = #9;
  LF = #10;
  CR = #13;
  CRLF = #13#10;
  BrTag = '<br>';

type
  { TStringExHelper }

  TStringHelperEx = type helper(TStringHelper) for string
    // Returns True for drive-absolute (D:...) or root-absolute (\... or /...) paths
    function IsPathAbsolute: boolean;

    // Converts a hex color string (e.g. '#RRGGBB' or 'RRGGBB') to a TColor value.
    function ToColor: TColor;

    // Replaces escape sequences like \n, \r, \t, \\, \" and Unicode \uXXXX with their actual characters.
    function UnescapeUnicode: string;

    // Escapes backslashes, double quotes, line breaks and tabs for safe embedding in JSON or similar text.
    function EscapeText: string;

    // Encodes the string for use in a URL query parameter or path segment, escaping special characters.
    function EncodeURLElement: string;

    // Decodes an HTTP/URL encoded string (e.g. %20 → space, + → space).
    function HTTPDecode: string;

    // Truncates a UTF-8 string to at most MaxBytes, optionally taking into account later encoding expansion.
    function Utf8Truncate(MaxBytes: integer; Encode: boolean): string;

    // Truncates a UTF-8 string by measuring the actual encoded length of each character, then returns the raw UTF-8 prefix.
    function Utf8TruncateWithEncoding(MaxBytes: integer; Encode: boolean): string;

    // Returns the byte position before the previous character, UTF-8 aware
    function Utf8PrevPos(APos: integer): integer;

    // Returns the position of the next UTF-8 character based on its leading byte
    function Utf8NextPos(APos: integer): integer;

    // Returns the number of UTF-8 characters in a string, accounting for multi-byte sequences
    function Utf8CharCount: integer;

    // Returns True if the trimmed string starts with '{' or '[', indicating a possible JSON object or array.
    function IsJson: boolean;

    // Validates the complete JSON syntax without raising exceptions
    function IsValidJson: boolean;

    // Converts a string to JSON and releases the temporary object
    function ToJSON: string;

    // Removes empty string fields from a JSON object (especially inside "params" and "lang") or empty URL parameters.
    function RemoveEmptyParams: string;

    // Saves the string content to a UTF-8 text file with the given filename.
    procedure SaveStringToFile(const FileName: string);

    // Saves the string to a temporary file and opens it with the default text editor.
    procedure OpenStringInTextEditor;

    // Extracts a text sample of at most MaxLen characters, trying to break at a sentence end or space.
    function ExtractTextSample(MaxLen: integer = 500): string;

    // Tries to parse and pretty-print the string as JSON; returns True on success and the formatted result in AFormatted.
    function TryFormatJson(out AFormatted: string): boolean;

    // Tries to parse a string in the form "IP:Port" (e.g. 127.0.0.1:8080) and returns the valid IP and port.
    function TryParseIPPort(out IP: string; out Port: word): boolean;

    // Loads the string as text into a TStringList; optional trailing empty line when string ends with newline
    function ToStringList(TrimAtEnd: boolean = False): TStringList;

    // Tries to interpret the string as an ISO 8601 date/time; returns True on success
    function ToDateTimeISOTry(out ADateTime: TDateTime): boolean;

    // Tries to convert the string to a Double, limiting length to 15 characters and trying multiple decimal separators
    function ToFloatTry(out Value: double; MaxLength: integer = 15): boolean;

    // Splits the string by spaces, keeping at most Count+1 parts
    function SplitByFirstSpaces(Count: integer = 1): TStringArray;

    // Checks if the string starts with a comparison operator, returning the operator and the rest
    function StartsWithOperator(out Op, Rest: string): boolean;

    // Returns True if the string begins with a bracket-surrounded capital letter followed by a space, e.g. "(A) "
    function StartsWithBracketAZ: boolean;

    // Detects whether the trimmed, lowercased string starts with one of the given "done" markers
    function StartsWithStrings(Strings: array of string): boolean;

    // Returns True if the string starts with the given character
    function StartsWithChar(const Ch: char = SpaceChar): boolean;

    // Returns True if the string ends with the given character
    function EndsWithChar(const Ch: char = SpaceChar): boolean;

    // Returns True if the trimmed string equals one of the given strings
    function IsOneOf(Strings: array of string): boolean;

    // Removes a leading substring (and a following single space) from the string if present
    function RemoveStrings(Strings: array of string): string;

    // Replaces all tab characters (#9) with a single space
    function ReplaceTabCharWithSpace: string;

    // Removes all spaces and trims the result
    function RemoveSpaceChar: string;

    // Returns the string without its trailing line break (CRLF, LF or CR), if present.
    function RemoveTrailingLineBreak: string;

    // Replaces any line breaks with the HTML <br> tag
    function ReplaceLineBreaks(Value: string = BrTag): string;

    // Returns the first line break sequence found in the text
    function DetectTextLineBreak: string;

    // Converts line breaks to the specified format
    function NormalizeTextLineBreaks(const ALineBreak: string): string;

    // Removes up to MaxSpaces leading spaces
    function TrimLeadingSpaces(MaxSpaces: integer = 1): string;

    // Removes up to MaxSpaces trailing spaces
    function TrimTrailingSpaces(MaxSpaces: integer = 1): string;

    // Percent-encodes all characters not in the safe set
    function AsEncodedUrl: string;

    // Checks whether a specific UTF-8 character in the string equals FindChar
    function IsUTF8Char(CharIndex: integer; FindChar: string = SpaceChar): boolean;

    // Returns the UTF-8 lower-case version of the string
    function UTF8Lower: string;

    // Returns the string repeated Count times
    function RepeatString(Count: integer): string;

    // Renders the string as a monospace bitmap and converts it to a Unicode block-character representation
    function ToASCIITextArt(const FontName: string = 'Monospace'; FontSize: integer = 12): string;

    // Validates whether the string is a well-formed email address, ignoring an optional "mailto:" prefix
    function IsEmail: boolean;

    // Validates whether the string is a URL (http, https, ftp) or contains a path separator
    function IsUrlSimilar: boolean;

    // Returns True if the string starts with a known scheme (://, mailto:, tel:, sms:)
    function HasUrlScheme: boolean;

    // Removes any backtick-enclosed blocks from the string, provided they are short enough
    function RemoveBacktickBlocks: string;

    // Returns the portion of the string before the first colon
    function SubStringBeforeColon: string;

    // Splits the string into name and hint parts at the first "//"
    procedure SplitStringByComment(out StartPart, EndPart: string);

    // Split the string by SplitChars and return the parts as a dynamic array
    function SplitIntoTwoParts(const SplitChars: string; Reverse: boolean = False): TStringArray;

    // Replaces each non-empty line with bullet characters matching the original line width, preserving line breaks.
    function MaskTextWithBullets(ACanvas: TCanvas; const ALineEnding: string): string;

    // Deletes the first character if it equals Ch
    function DeleteFirstChar(const Ch: char): string;

    // Removes the first occurrence of SubStr (forward or reverse search)
    function RemoveFirstSubstring(const SubStr: string; Reverse: boolean = False): string;

    // Adds a combining character after every character except newlines
    function ApplyCombiningChar(const ACombiningChar: string = #$0335): string;

    // Prepends a number of spaces (IndentLevel * Factor) to the string, modifying it in place
    procedure AddIndent(IndentLevel: integer; Factor: integer = 2);

    // Removes leading space pairs (2 spaces = 1 indent level) and returns the removed level
    function ExtractIndent(out AIndentLevel: integer): string;

    // Returns substring containing all whitespace characters at the beginning
    function GetLeadingWhitespace: string;

    // Returns substring containing all whitespace characters at the end
    function GetTrailingWhitespace: string;

    // Adjusts Target so that its leading and trailing whitespace exactly matches Self
    function PreserveIndentation(const Source: string): string;

    // Replace all occurrences of OldPattern with NewPattern.
    function ReplaceAll(const OldPattern, NewPattern: string; IgnoreCase: boolean = False): string;

    // Normalize Unicode dashes for terminal compatibility.
    function NormalizeTerminalText: string;

    // Decode a single HTML entity (like '&#39;' or '&amp;') into the corresponding character.
    // Returns the decoded character, or empty string if the entity is invalid or unknown.
    function DecodeHtmlEntity: string;

    // Encode special HTML characters into entities.
    function HtmlEncode: string;

    // Decode HTML entities back to characters.
    function HtmlDecode: string;

    // Percent-encode the string according to RFC 3986.
    function UrlEncode: string;

    // Decode a percent-encoded URL string.
    function UrlDecode: string;

    // Replace all matches of Pattern with Replacement using case-insensitive regex.
    function RegexReplace(const Pattern, Replacement: string): string;

    // Check if the string matches the given regular expression pattern.
    function RegexMatch(const Pattern: string): boolean;

    // Extract substring between StartMarker and EndMarker.
    function ExtractBetween(const StartMarker, EndMarker: string): string;

    // Returns True if the backslash at position Index is escaped
    // (preceded by an odd number of backslashes), meaning it is
    // a literal backslash, not the start of an RTF command.
    function IsEscapedBackslash(Index: integer): boolean;

    // Compares strings ignoring differences in line ending format.
    function EqualNormalized(const AValue: string; ACaseSensitive: boolean = True): boolean;

    // Decodes &#NNN; and &#xHH; entities to UTF-8 bytes
    function DecodeNumericEntities: string;

    // Strips HTML tags, script and style blocks, decodes common entities
    function StripHtmlTags: string;

    // Returns a shortened preview preserving the beginning and end of the text
    function Preview(MaxLength: integer; FormatJson: boolean = True; NormalizeLineBreaks: boolean = True;
      NormalizeTabs: boolean = True): string;
  end;

  {TRawByteStringHelper}

  TRawByteStringHelper = type helper for rawbytestring
    // Validates a UTF-8 byte sequence, rejecting invalid, truncated, overlong and out-of-range encodings
    function IsValidUTF8: boolean;

    // Returns True for drive-absolute (D:...) or root-absolute (\... or /...) paths
    function IsPathAbsolute: boolean;

    // Returns the byte position before the previous character, UTF-8 aware
    function Utf8PrevPos(APos: integer): integer;

    // Returns the position of the next UTF-8 character based on its leading byte
    function Utf8NextPos(APos: integer): integer;

    // Returns the number of UTF-8 characters in a string, accounting for multi-byte sequences
    function Utf8CharCount: integer;
  end;

  { TCaptionHelper }

  TCaptionHelper = type helper for TCaption
    // Replace from string class
    function Replace(const Old, New: string): TCaption;

    // Compares strings ignoring differences in line ending format.
    function EqualNormalized(const AValue: string): boolean;
  end;

  { String Ex Methods }

// Searches backwards for SubStr in S starting at Offset; returns 1-based position or 0 if not found.
function PosExReverse(const SubStr, S: unicodestring; Offset: SizeInt = -1): SizeInt;

// Returns position of ASubstr in AText starting at AStart, or 0 when not found
function PosFrom(const ASubstr, AText: string; AStart: integer): integer;

// Returns UTF-8 bytes tagged with CP_UTF8 to avoid implicit recoding
function WideCharToUtf8(const C: widechar): rawbytestring;

// Returns the longest string from an array of strings.
function LongestString(const Values: TStringArray; MinLength: integer = 0): string;

// Converts a TDateTime value to ISO 8601 string (yyyy-mm-dd or yyyy-mm-ddThh:mm:ss), empty string if zero.
function DateTimeToStringISO(Value: TDateTime; ADisplayTime: boolean = True): string;

// Converts a TDateTime value to a string using system short date and long time format, empty string if zero.
function DateTimeToString(Value: TDateTime; ADisplayTime: boolean = True): string;

// Converts a floating point value to its string representation using default format settings.
function FloatToString(Value: double): string;

// Converts a floating point value to its string representation using the provided TFormatSettings.
function FloatToString(Value: double; FS: TFormatSettings): string;

// Formats milliseconds as a compact duration
function FormatElapsed(AMilliseconds: QWord): string;

// Converts a byte count to a human-readable string using KB, MB, or GB units
function BytesToHuman(const B: int64): string;

// Returns the Levenshtein edit distance between two strings
function LevenshteinDistance(const S1, S2: string): integer;

implementation

{%Region -fold String Ex Methods}

function PosExReverse(const SubStr, S: unicodestring; Offset: SizeInt = -1): SizeInt;
var
  i, MaxLen, SubLen: SizeInt;
  // SubFirst: widechar;
  pc: pwidechar;
begin
  Result := 0; // Initialize result to 0 (not found)
  SubLen := Length(SubStr); // Get length of the substring
  if Offset < 0 then Offset := Length(S);

  // Check if the substring is not empty and Offset is valid
  if (SubLen > 0) and (Offset > 0) and (Offset <= Length(S)) then
  begin
    MaxLen := Length(S) - SubLen + 1; // Adjust max starting index to include end of the string
    // SubFirst := SubStr[1]; // Get the first character of the substring

    // Search backwards, starting from Offset
    for i := Offset downto 1 do
    begin
      // Ensure there is enough space left for the substring
      if (i <= MaxLen) then
      begin
        pc := @S[i]; // Pointer to the current position

        // Check for a match with the substring
        if (CompareWord(SubStr[1], pc^, SubLen) = 0) then
        begin
          Result := i; // Return the found position
          Exit; // Exit the function
        end;
      end;
    end;
  end;
end;

function PosFrom(const ASubstr, AText: string; AStart: integer): integer;
var
  Partial: string;
begin
  if AStart < 1 then
    AStart := 1;
  if AStart > Length(AText) then
    Exit(0);
  Partial := Copy(AText, AStart, MaxInt);
  Result := Pos(ASubstr, Partial);
  if Result > 0 then
    Result := Result + AStart - 1;
end;

function WideCharToUtf8(const C: widechar): rawbytestring;
var
  U: unicodestring;
begin
  U := C;
  Result := UTF8Encode(U);
  SetCodePage(Result, CP_UTF8, False);
end;

function LongestString(const Values: TStringArray; MinLength: integer = 0): string;
var
  I: integer;
begin
  Result := string.Empty;
  for I := Low(Values) to High(Values) do
    if Length(Values[I]) > Length(Result) then
      Result := Values[I];

  // If the longest string is shorter than the required minimum, return empty
  if Length(Result) < MinLength then
    Result := string.Empty;
end;

function DateTimeToStringISO(Value: TDateTime; ADisplayTime: boolean = True): string;
var
  FS: TFormatSettings;
const
  MaxDT: TDateTime = 2958465.999988426; // 31.12.9999 23:59:59
begin
  if (Value > MaxDT) then
    Value := 0;

  if (Value <> 0) then
  begin
    FS := DefaultFormatSettings;
    FS.DateSeparator := '-';
    FS.TimeSeparator := ':';
    FS.ShortDateFormat := 'yyyy-mm-dd';
    FS.ShortTimeFormat := 'hh:nn:ss';

    if (Frac(Value) = 0) or (not ADisplayTime) then
      Result := FormatDateTime('yyyy"-"mm"-"dd', Value, FS)
    else
      Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss', Value, FS);
  end
  else
    Result := string.Empty;
end;

function DateTimeToString(Value: TDateTime; ADisplayTime: boolean = True): string;
var
  TimeFmt: string;
begin
  if (Value <> 0) then
  begin
    if (not ADisplayTime) then
      Result := FormatDateTime(FormatSettings.ShortDateFormat, Value)
    else
    begin
      TimeFmt := StringReplace(FormatSettings.LongTimeFormat, 'h', 'hh', [rfReplaceAll]);
      Result := FormatDateTime(FormatSettings.ShortDateFormat + ' ' + TimeFmt, Value);
    end;
  end
  else
    Result := string.Empty;
end;

function FloatToString(Value: double): string;
begin
  Result := FloatToStr(Value);
end;

function FloatToString(Value: double; FS: TFormatSettings): string;
begin
  Result := FloatToStr(Value, FS);
end;

function FormatElapsed(AMilliseconds: QWord): string;
var
  Seconds: QWord;
  Minutes: QWord;
  Hours: QWord;
  Fraction: QWord;
begin
  Seconds := AMilliseconds div 1000;
  Fraction := (AMilliseconds mod 1000) div 10;
  Minutes := Seconds div 60;
  Hours := Minutes div 60;

  if Hours > 0 then
    Result := Format('%s:%s:%s', [IntToStr(Hours).PadLeft(2, '0'), IntToStr(Minutes mod 60).PadLeft(2, '0'),
      IntToStr(Seconds mod 60).PadLeft(2, '0')])
  else if Minutes > 0 then
    Result := Format('%s:%s', [IntToStr(Minutes).PadLeft(2, '0'), IntToStr(Seconds mod 60).PadLeft(2, '0')])
  else
    Result := IntToStr(Seconds) + '.' + IntToStr(Fraction).PadLeft(2, '0') + 's';
end;

function BytesToHuman(const B: int64): string;
begin
  if B >= int64(1024) * 1024 * 1024 then
    Result := FormatFloat('0.00', B / (1024.0 * 1024 * 1024)) + ' GB'
  else if B >= 1024 * 1024 then
    Result := FormatFloat('0.00', B / (1024.0 * 1024)) + ' MB'
  else if B >= 1024 then
    Result := FormatFloat('0.00', B / 1024.0) + ' KB'
  else
    Result := IntToStr(B) + ' B';
end;

function LevenshteinDistance(const S1, S2: string): integer;
var
  I, J, Diag, Up, Left, Best: integer;
  Prev, Cur: array of integer;
begin
  if Length(S1) = 0 then
    Exit(Length(S2));
  if Length(S2) = 0 then
    Exit(Length(S1));
  Prev := nil;
  Cur := nil;
  SetLength(Prev, Length(S2) + 1);
  SetLength(Cur, Length(S2) + 1);
  for J := 0 to Length(S2) do
    Prev[J] := J;
  for I := 1 to Length(S1) do
  begin
    Cur[0] := I;
    for J := 1 to Length(S2) do
    begin
      if S1[I] = S2[J] then
        Cur[J] := Prev[J - 1]
      else
      begin
        Diag := Prev[J - 1];
        Up := Prev[J];
        Left := Cur[J - 1];
        Best := Diag;
        if Up < Best then
          Best := Up;
        if Left < Best then
          Best := Left;
        Cur[J] := Best + 1;
      end;
    end;
    // Swap rows without reallocating, Prev becomes the finished Cur
    for J := 0 to Length(S2) do
    begin
      Left := Prev[J];
      Prev[J] := Cur[J];
      Cur[J] := Left;
    end;
  end;
  Result := Prev[Length(S2)];
end;

{%EndRegion}

{%Region -fold StringExHelper}

function TStringHelperEx.IsPathAbsolute: boolean;
begin
  {$IFDEF WINDOWS}
  if (System.Length(Self) >= 2) and (Self[2] = ':') then
    Exit(True);
  {$ENDIF}
  Result := (System.Length(Self) >= 1) and ((Self[1] = PathDelim) or (Self[1] = '/'));
end;

function TStringHelperEx.ToColor: TColor;
var
  S: string;
  R, G, B: byte;
begin
  // Remove leading #
  S := Self.Trim;

  if (S.Length = 7) and (S[1] = '#') then
    System.Delete(S, 1, 1);

  // Parse RRGGBB
  R := StrToInt('$' + System.Copy(S, 1, 2));
  G := StrToInt('$' + System.Copy(S, 3, 2));
  B := StrToInt('$' + System.Copy(S, 5, 2));

  // Build TColor
  Result := RGBToColor(R, G, B);
end;

function TStringHelperEx.UnescapeUnicode: string;
var
  i: integer;
  Code: string;
  tmp: integer;
begin
  // Initialize result
  Result := string.Empty;
  i := 1;

  // Loop through the input string
  while i <= Self.Length do
  begin
    // Handle Unicode escape sequence \uXXXX
    if (Self[i] = '\') and (i + 5 <= Self.Length) and (Self[i + 1] = 'u') then
    begin
      Code := System.Copy(Self, i + 2, 4);
      // Convert hexadecimal code to integer
      if TryStrToInt('$' + Code, tmp) and (tmp <= $FFFF) then
        // Explicit conversion to AnsiChar to remove warnings
        Result := Result + string(widechar(tmp))
      else
        Result := Result + '\u' + Code; // Keep original if conversion fails
      Inc(i, 6);
    end
    // Handle standard escape sequences \r, \n, \t, \\, \"
    else if (Self[i] = '\') and (i < Self.Length) then
    begin
      case Self[i + 1] of
        'r': Result := Result + CR;
        'n': Result := Result + LF;
        't': Result := Result + TabChar;
        '\': Result := Result + '\';
        '"': Result := Result + '"';
        else
          Result := Result + '\' + Self[i + 1]; // Keep unknown escapes as-is
      end;
      Inc(i, 2);
    end
    // Append normal character
    else
    begin
      Result := Result + Self[i];
      Inc(i);
    end;
  end;
end;

function TStringHelperEx.EscapeText: string;
begin
  Result := Self;

  // 1. Backslash must be escaped first!
  Result := StringReplace(Result, '\', '\\', [rfReplaceAll]);

  // 2. Double quotes will break the JSON string if not escaped
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);

  // 3. Line breaks (Enter) must be replaced with \n
  Result := StringReplace(Result, CRLF, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, LF, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, CR, '\r', [rfReplaceAll]);

  // 4. Tabs are also problematic
  Result := StringReplace(Result, #9, '\t', [rfReplaceAll]);
end;

function TStringHelperEx.EncodeURLElement: string;
const
  NotAllowed = [';', '/', '?', ':', '@', '=', '&', '#', '+', '_', '<', '>', '"', '%', '{', '}', '|', '\', '^', '~', '[', ']', '`'];
var
  i, o, l: integer;
  h: string[2];
  P: pchar;
  c: ansichar;
begin
  Result := string.Empty;
  l := Self.Length;
  if (l = 0) then Exit;
  SetLength(Result, l * 3);
  P := PChar(Result);
  for I := 1 to L do
  begin
    C := Self[i];
    O := Ord(c);
    if (O <= $20) or (O >= $7F) or (c in NotAllowed) then
    begin
      P^ := '%';
      Inc(P);
      h := IntToHex(Ord(c), 2);
      p^ := h[1];
      Inc(P);
      p^ := h[2];
      Inc(P);
    end
    else
    begin
      P^ := c;
      Inc(p);
    end;
  end;
  SetLength(Result, P - PChar(Result));
end;

function TStringHelperEx.HTTPDecode: string;
var
  S, SS, R: pchar;
  L: integer;
  HexChar1, HexChar2: char;
  DecodedByte: byte;
begin
  L := Self.Length;
  Result := string.Empty;
  SetLength(Result, L);
  if (L = 0) then
    exit;
  S := PChar(Self);
  SS := S;
  R := PChar(Result);
  while (S - SS) < L do
  begin
    case S^ of
      '+': R^ := SpaceChar;
      '%':
      begin
        // Ensure at least two characters remain after '%'
        if (S - SS + 2) < L then
        begin
          HexChar1 := (S + 1)^;
          HexChar2 := (S + 2)^;
          // Check if both characters are valid hexadecimal digits
          if (HexChar1 in ['0'..'9', 'A'..'F', 'a'..'f']) and (HexChar2 in ['0'..'9', 'A'..'F', 'a'..'f']) then
          begin
            // Convert hex pair to byte value
            DecodedByte := 0;
            if HexChar1 <= '9' then
              DecodedByte := (Ord(HexChar1) - Ord('0')) * 16
            else
              DecodedByte := ((Ord(UpCase(HexChar1)) - Ord('A')) + 10) * 16;
            if HexChar2 <= '9' then
              Inc(DecodedByte, Ord(HexChar2) - Ord('0'))
            else
              Inc(DecodedByte, (Ord(UpCase(HexChar2)) - Ord('A')) + 10);
            R^ := Chr(DecodedByte);
            Inc(S, 2); // Skip the two hex digits (loop will do one more Inc)
          end
          else
          begin
            // Not a valid hex sequence, keep the '%' as is
            R^ := '%';
          end;
        end
        else
        begin
          // Not enough characters left, keep the '%' as is
          R^ := '%';
        end;
      end;
      else
        R^ := S^;
    end;
    Inc(R);
    Inc(S);
  end;
  SetLength(Result, R - PChar(Result));
end;

function TStringHelperEx.Utf8Truncate(MaxBytes: integer; Encode: boolean): string;
var
  p, startPtr: pchar;
  CharLen: integer;
  PredictedSize: integer;
  CurrentTotal: integer;
begin
  Result := string.Empty;
  if (Self = string.Empty) or (MaxBytes <= 0) then Exit;

  p := PChar(Self);
  startPtr := p;
  CurrentTotal := 0;

  while (p^ <> #0) do
  begin
    // 1. Determine UTF-8 character length (1-4 bytes)
    {$NOTES OFF}
    CharLen := UTF8CodepointSize(p);
    {$NOTES ON}

    // 2. Predict the size of the character after encoding/escaping
    if Encode then
    begin
      // URL Encoding logic:
      // Safe chars [A-Z, a-z, 0-9, -, _, ., ~] remain 1 byte.
      // All other bytes are converted to %XX format (3 bytes per 1 input byte).
      if (p^ in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '~']) then
        PredictedSize := 1
      else
        PredictedSize := CharLen * 3;
    end
    else
    begin
      // Escaping logic:
      // Control chars \, ", LF, CR, Tab are replaced with 2-byte sequences (e.g. \n).
      // Other UTF-8 characters remain as-is (their original byte length).
      if (p^ in ['\', '"', LF, CR, TabChar]) then
        PredictedSize := 2
      else
        PredictedSize := CharLen;
    end;

    // 3. Check if the encoded character fits within the remaining byte budget
    if CurrentTotal + PredictedSize <= MaxBytes then
    begin
      Inc(CurrentTotal, PredictedSize);
      Inc(p, CharLen); // Move pointer to the start of the next UTF-8 character
    end
    else
      Break; // Limit exceeded, stop processing
  end;

  // 4. Perform a single memory allocation and copy the resulting substring
  if p > startPtr then
    SetString(Result, startPtr, p - startPtr)
  else
    Result := string.Empty;
end;

function TStringHelperEx.Utf8TruncateWithEncoding(MaxBytes: integer; Encode: boolean): string;
var
  p, startPtr: pchar;
  CharLen: integer;
  CurrentChar, EncodedChar: string;
  CurrentTotalBytes: integer;
begin
  Result := string.Empty;
  if (Self = string.Empty) or (MaxBytes <= 0) then Exit;

  p := PChar(Self);
  startPtr := p;
  CurrentTotalBytes := 0;

  while (p^ <> #0) do
  begin
    {$NOTES OFF}
    CharLen := UTF8CodepointSize(p);
    {$NOTES ON}
    SetString(CurrentChar, p, CharLen);

    if Encode then
      EncodedChar := CurrentChar.EncodeURLElement
    else
      EncodedChar := CurrentChar.EscapeText;

    if CurrentTotalBytes + EncodedChar.Length <= MaxBytes then
    begin
      Inc(CurrentTotalBytes, EncodedChar.Length);
      Inc(p, CharLen);
    end
    else
      Break;
  end;

  // Only allocate Result ONCE at the end
  if p > startPtr then
    SetString(Result, startPtr, p - startPtr);
end;

function TStringHelperEx.Utf8PrevPos(APos: integer): integer;
begin
  Result := APos - 1;
  while (Result > 0) and ((byte(Self[Result + 1]) and $C0) = $80) do
    Dec(Result);
end;

function TStringHelperEx.Utf8NextPos(APos: integer): integer;
var
  C: byte;
begin
  if (APos < 1) or (APos > System.Length(Self)) then
    Exit(APos);
  C := byte(Self[APos]);
  if C < $80 then Exit(APos + 1);
  if C < $E0 then Exit(APos + 2);
  if C < $F0 then Exit(APos + 3);
  Result := APos + 4;
end;

function TStringHelperEx.Utf8CharCount: integer;
var
  I: integer;
begin
  Result := 0;
  I := 1;
  while I <= System.Length(Self) do
  begin
    I := Self.Utf8NextPos(I);
    Inc(Result);
  end;
end;

function TStringHelperEx.IsJson: boolean;
var
  Trimmed: string;
begin
  Trimmed := Self.TrimLeft;
  // Check first character – must be object or array
  if (Trimmed = '') or not ((Trimmed[1] = '{') or (Trimmed[1] = '[')) then
    Exit(False);

  // Trim trailing whitespace and verify matching closing bracket
  Trimmed := Trimmed.TrimRight;
  Result := ((Trimmed[1] = '{') and (Trimmed[System.Length(Trimmed)] = '}')) or ((Trimmed[1] = '[') and
    (Trimmed[System.Length(Trimmed)] = ']'));
end;

function TStringHelperEx.IsValidJson: boolean;
var
  Position, TextLength: SizeInt;

  function IsDigit(AChar: char): boolean;
  begin
    Result := (AChar >= '0') and (AChar <= '9');
  end;

  procedure SkipWhitespace;
  begin
    while Position <= TextLength do
    begin
      if not (Self[Position] in [#9, #10, #13, #32]) then
        Break;

      Inc(Position);
    end;
  end;

  function ParseString: boolean;
  var
    C: char;
  begin
    Result := False;

    if (Position > TextLength) or (Self[Position] <> '"') then
      Exit;

    Inc(Position);

    while Position <= TextLength do
    begin
      C := Self[Position];

      if C = '"' then
      begin
        Inc(Position);
        Exit(True);
      end;

      if Ord(C) < $20 then
        Exit;

      if C = '\' then
      begin
        Inc(Position);

        if Position > TextLength then
          Exit;

        C := Self[Position];

        if C = 'u' then
        begin
          Inc(Position);

          if Position + 3 > TextLength then
            Exit;

          if not (Self[Position] in ['0'..'9', 'a'..'f', 'A'..'F']) then
            Exit;

          if not (Self[Position + 1] in ['0'..'9', 'a'..'f', 'A'..'F']) then
            Exit;

          if not (Self[Position + 2] in ['0'..'9', 'a'..'f', 'A'..'F']) then
            Exit;

          if not (Self[Position + 3] in ['0'..'9', 'a'..'f', 'A'..'F']) then
            Exit;

          Inc(Position, 4);
          Continue;
        end;

        if not (C in ['"', '\', '/', 'b', 'f', 'n', 'r', 't']) then
          Exit;
      end;

      Inc(Position);
    end;
  end;

  function ParseNumber: boolean;
  begin
    Result := False;

    if Position > TextLength then
      Exit;

    if Self[Position] = '-' then
      Inc(Position);

    if Position > TextLength then
      Exit;

    if Self[Position] = '0' then
      Inc(Position)
    else
    begin
      if not (Self[Position] in ['1'..'9']) then
        Exit;

      while (Position <= TextLength) and IsDigit(Self[Position]) do
        Inc(Position);
    end;

    if (Position <= TextLength) and (Self[Position] = '.') then
    begin
      Inc(Position);

      if (Position > TextLength) or not IsDigit(Self[Position]) then
        Exit;

      while (Position <= TextLength) and IsDigit(Self[Position]) do
        Inc(Position);
    end;

    if (Position <= TextLength) and (Self[Position] in ['e', 'E']) then
    begin
      Inc(Position);

      if (Position <= TextLength) and (Self[Position] in ['+', '-']) then
        Inc(Position);

      if (Position > TextLength) or not IsDigit(Self[Position]) then
        Exit;

      while (Position <= TextLength) and IsDigit(Self[Position]) do
        Inc(Position);
    end;

    Result := True;
  end;

  function ParseValue(Depth: integer): boolean;
  var
    IsObject: boolean;
  begin
    Result := False;

    if Depth > 256 then
      Exit;

    SkipWhitespace;

    if Position > TextLength then
      Exit;

    case Self[Position] of
      '{', '[':
      begin
        IsObject := Self[Position] = '{';
        Inc(Position);
        SkipWhitespace;

        if IsObject then
        begin
          if (Position <= TextLength) and (Self[Position] = '}') then
          begin
            Inc(Position);
            Exit(True);
          end;
        end
        else
        begin
          if (Position <= TextLength) and (Self[Position] = ']') then
          begin
            Inc(Position);
            Exit(True);
          end;
        end;

        while Position <= TextLength do
        begin
          if IsObject then
          begin
            if not ParseString then
              Exit;

            SkipWhitespace;

            if (Position > TextLength) or (Self[Position] <> ':') then
              Exit;

            Inc(Position);
          end;

          if not ParseValue(Depth + 1) then
            Exit;

          SkipWhitespace;

          if Position > TextLength then
            Exit;

          if IsObject then
          begin
            if Self[Position] = '}' then
            begin
              Inc(Position);
              Exit(True);
            end;
          end
          else
          begin
            if Self[Position] = ']' then
            begin
              Inc(Position);
              Exit(True);
            end;
          end;

          if Self[Position] <> ',' then
            Exit;

          Inc(Position);
          SkipWhitespace;
        end;
      end;

      '"':
        Result := ParseString;

      't':
      begin
        Result := System.Copy(Self, Position, 4) = 'true';
        if Result then
          Inc(Position, 4);
      end;

      'f':
      begin
        Result := System.Copy(Self, Position, 5) = 'false';
        if Result then
          Inc(Position, 5);
      end;

      'n':
      begin
        Result := System.Copy(Self, Position, 4) = 'null';
        if Result then
          Inc(Position, 4);
      end;

      '-', '0'..'9':
        Result := ParseNumber;
      else
        ;
    end;
  end;

begin
  Result := False;

  TextLength := System.Length(Self);
  if TextLength = 0 then
    Exit;

  Position := 1;

  if not ParseValue(0) then
    Exit;

  SkipWhitespace;

  Result := Position > TextLength;
end;

function TStringHelperEx.ToJSON: string;
var
  JsonString: TJSONString;
begin
  JsonString := TJSONString.Create(Self);
  try
    Result := JsonString.AsJSON;
  finally
    JsonString.Free;
  end;
end;

function TStringHelperEx.RemoveEmptyParams: string;
var
  JsonData: TJSONData;
  JsonObj, ParamsObj, LangObjJson: TJSONObject;
  LangObj: TJSONData;
  I: integer;
  Params: TStringList;
begin
  Result := Self;

  // Check if input looks like JSON
  if (Self.Length > 0) and (Self[1] = '{') then
  begin
    try
      JsonData := GetJSON(Self);
      try
        if JsonData.JSONType = jtObject then
        begin
          JsonObj := TJSONObject(JsonData);

          if JsonObj.FindPath('params') <> nil then
          begin
            ParamsObj := TJSONObject(JsonObj.FindPath('params'));

            // Clean "lang" object
            LangObj := ParamsObj.FindPath('lang');
            if (LangObj <> nil) and (LangObj.JSONType = jtObject) then
            begin
              LangObjJson := TJSONObject(LangObj);
              for I := LangObjJson.Count - 1 downto 0 do
                if LangObjJson.Items[I].AsString = string.Empty then
                  LangObjJson.Delete(I);
            end;

            // Remove other empty string fields in params
            for I := ParamsObj.Count - 1 downto 0 do
              if (ParamsObj.Items[I].JSONType = jtString) and (ParamsObj.Items[I].AsString = string.Empty) then
                ParamsObj.Delete(I);
          end;

          Result := JsonObj.AsJSON;
          Exit;
        end;
      finally
        JsonData.Free;
      end;
    except
      on E: Exception do
        // Invalid JSON, fall through to URL processing
    end;
  end;

  // Treat as URL parameters
  Params := TStringList.Create;
  try
    Params.Delimiter := '&';
    Params.StrictDelimiter := True;
    Params.DelimitedText := Self;

    for I := Params.Count - 1 downto 0 do
      if Pos('=', Params[I]) > 0 then
        if System.Copy(Params[I], Pos('=', Params[I]) + 1, MaxInt) = string.Empty then
          Params.Delete(I);

    // Rebuild URL string with &
    Result := string.Empty;
    for I := 0 to Params.Count - 1 do
      if I = 0 then
        Result := Params[I]
      else
        Result := Result + '&' + Params[I];
  finally
    Params.Free;
  end;
end;

procedure TStringHelperEx.SaveStringToFile(const FileName: string);
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Text := Self;
    SL.SaveToFile(FileName, TEncoding.UTF8);
  finally
    SL.Free;
  end;
end;

procedure TStringHelperEx.OpenStringInTextEditor;
var
  SL: TStringList;
  FileName: string;
begin
  FileName := GetTempFileName(GetTempDir, 'txt_') + '.txt';

  SL := TStringList.Create;
  try
    SL.Text := Self;
    SL.SaveToFile(FileName); // save string to temp file
  finally
    SL.Free;
  end;

  // open with associated editor
  OpenDocument(FileName);
end;

function TStringHelperEx.ExtractTextSample(MaxLen: integer = 500): string;
var
  s: string;
  L, CutPosChar, i: integer;
  ch: string;
begin
  s := Self.Trim;
  L := UTF8Length(s); // character count
  if L <= MaxLen then
    Exit(s);

  // Try to cut at sentence boundary (. ! ?) followed by space
  CutPosChar := 0;
  for i := MaxLen downto 1 do
  begin
    // get i-th character
    ch := UTF8Copy(s, i, 1);
    if (ch = '.') or (ch = '!') or (ch = '?') then
    begin
      // check next character is space, if exists
      if (i < L) and (UTF8Copy(s, i + 1, 1) = ' ') then
      begin
        CutPosChar := i;
        Break;
      end;
    end;
  end;

  // If not found, try to cut at space
  if CutPosChar = 0 then
  begin
    for i := MaxLen downto 1 do
    begin
      if UTF8Copy(s, i, 1) = ' ' then
      begin
        CutPosChar := i;
        Break;
      end;
    end;
  end;

  // Fallback
  if CutPosChar = 0 then
    CutPosChar := MaxLen;

  Result := UTF8Copy(s, 1, CutPosChar);
  // Optionally trim trailing space (already done by cutting at space or punctuation+space)
  Result := Result.Trim; // Trim works on bytes, but trailing spaces are ASCII, safe.
end;

function TStringHelperEx.TryFormatJson(out AFormatted: string): boolean;
var
  JsonData: TJSONData;
begin
  Result := False;
  AFormatted := Self;

  if not Self.IsJson then
    Exit;

  try
    // Try parse JSON
    JsonData := GetJSON(Self);
    try
      // Format with 2 spaces indent
      if Assigned(JsonData) then
        AFormatted := JsonData.FormatJSON([], 2);
      Result := True;
    finally
      JsonData.Free;
    end;
  except
    on E: Exception do
    begin
      // Not valid JSON
      Result := False;
    end;
  end;
end;

function TStringHelperEx.TryParseIPPort(out IP: string; out Port: word): boolean;
var
  Parts, IPParts: TStringList;
  i, Val: integer;
  ok: boolean;
  S: string;
begin
  S := Self.Trim;
  Result := False;
  Parts := TStringList.Create;
  try
    Parts.Delimiter := ':';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := S;
    if Parts.Count <> 2 then
      Exit;

    IP := Parts[0];

    // Validate the IP part (four numbers 0..255 separated by dots)
    IPParts := TStringList.Create;
    try
      IPParts.Delimiter := '.';
      IPParts.StrictDelimiter := True;
      IPParts.DelimitedText := IP;
      if IPParts.Count <> 4 then
        Exit;

      ok := True;
      for i := 0 to 3 do
      begin
        if not TryStrToInt(IPParts[i], Val) or (Val < 0) or (Val > 255) then
        begin
          ok := False;
          Break;
        end;
      end;
      if not ok then
        Exit;
    finally
      IPParts.Free;
    end;

    // Validate the port number (1..65535)
    if not TryStrToInt(Parts[1], Val) or (Val < 1) or (Val > 65535) then
      Exit;

    Port := Val;
    Result := True;
  finally
    Parts.Free;
  end;
end;

function TStringHelperEx.ToStringList(TrimAtEnd: boolean = False): TStringList;
begin
  Result := TStringList.Create;
  try
    Result.Text := Self;
    if (Self <> string.Empty) and (Self[System.Length(Self)] in [LF, CR]) and (not TrimAtEnd) then
      Result.Add(string.Empty);
  except
    Result.Free;
    raise;
  end;
end;

function TStringHelperEx.ToDateTimeISOTry(out ADateTime: TDateTime): boolean;
var
  FS: TFormatSettings;
  SFixed, STrimmed: string;
begin
  ADateTime := 0;
  // Require a digit at the start and a plausible date length, otherwise
  // short text like T1 or 1T is misread as a day of the current month
  STrimmed := SysUtils.Trim(Self);
  if (System.Length(STrimmed) < 8) or (not (STrimmed[1] in ['0'..'9'])) then
    Exit(False);
  // Reject strings with a comma, they carry task text after the date and
  // the date parser silently stops before the trailing part
  if Pos(',', STrimmed) > 0 then
    Exit(False);

  SFixed := StringReplace(Self, 'T', SpaceChar, [rfReplaceAll]);
  SFixed := StringReplace(SFixed, 'Z', string.Empty, [rfReplaceAll]);
  SFixed := StringReplace(SFixed, '.', '-', [rfReplaceAll]);

  FS := DefaultFormatSettings;
  FS.DateSeparator := '-';
  FS.TimeSeparator := ':';
  FS.ShortDateFormat := 'yyyy-mm-dd';
  FS.ShortTimeFormat := 'hh:nn:ss';

  Result := TryStrToDateTime(SFixed, ADateTime, FS);
  if not Result then
  begin
    FS := DefaultFormatSettings;
    Result := TryStrToDateTime(Self, ADateTime, FS);
  end;
end;

function TStringHelperEx.ToFloatTry(out Value: double; MaxLength: integer = 15): boolean;
var
  FS: TFormatSettings;
begin
  if System.Length(Self) > MaxLength then
    Exit(False);
  Result := TryStrToFloat(Self, Value);
  if (not Result) then
  begin
    FS.DecimalSeparator := '.';
    Result := TryStrToFloat(Self, Value, FS);
    if (not Result) then
    begin
      FS.DecimalSeparator := ',';
      Result := TryStrToFloat(Self, Value, FS);
    end;
  end;
end;

function TStringHelperEx.SplitByFirstSpaces(Count: integer = 1): TStringArray;
var
  SpacePos, i: integer;
  Remaining: string;
begin
  Result := nil;
  if Count < 1 then Count := 1;

  SetLength(Result, 0);
  Remaining := Self;

  for i := 1 to Count do
  begin
    SpacePos := Pos(SpaceChar, Remaining);
    if SpacePos = 0 then
      Break;

    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := System.Copy(Remaining, 1, SpacePos - 1);
    Remaining := System.Copy(Remaining, SpacePos + 1, System.Length(Remaining));
  end;

  // Add whatever is left as the last part
  SetLength(Result, System.Length(Result) + 1);
  Result[High(Result)] := Remaining;
end;

function TStringHelperEx.StartsWithOperator(out Op, Rest: string): boolean;
const
  Ops: array[0..8] of string = ('>=', '<=', '<>', '!=', '=', '>', '<', '!', '#');
var
  i: integer;
begin
  for i := 0 to High(Ops) do
    if StartsText(Ops[i], Self) then
    begin
      Op := Ops[i];
      Rest := SysUtils.Trim(System.Copy(Self, System.Length(Ops[i]) + 1, MaxInt));
      Exit(True);
    end;
  Op := string.Empty;
  Rest := Self;
  Result := False;
end;

function TStringHelperEx.StartsWithBracketAZ: boolean;
var
  C: char;
begin
  Result := False;
  if System.Length(Self) < 4 then
    Exit;
  if Self[1] <> '(' then
    Exit;
  C := Self[2];
  if not (C in ['A'..'Z']) then
    Exit;
  if Self[3] <> ')' then
    Exit;
  if Self[4] <> SpaceChar then
    Exit;
  Result := True;
end;

function TStringHelperEx.StartsWithStrings(Strings: array of string): boolean;
var
  i: integer;
  LowerInput: string;
begin
  Result := False;
  LowerInput := SysUtils.Trim(System.LowerCase(Self));
  for i := 0 to High(Strings) do
  begin
    if LowerInput.StartsWith(LowerCase(Strings[i])) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function TStringHelperEx.StartsWithChar(const Ch: char = SpaceChar): boolean;
begin
  Result := (Self <> string.Empty) and (Self[1] = Ch);
end;

function TStringHelperEx.EndsWithChar(const Ch: char = SpaceChar): boolean;
begin
  Result := (Self <> string.Empty) and (Self[System.Length(Self)] = Ch);
end;

function TStringHelperEx.IsOneOf(Strings: array of string): boolean;
var
  TrimmedInput: string;
  I: integer;
begin
  TrimmedInput := SysUtils.Trim(Self);
  Result := False;
  for I := Low(Strings) to High(Strings) do
    if Strings[I] = TrimmedInput then
    begin
      Result := True;
      Break;
    end;
end;

function TStringHelperEx.RemoveStrings(Strings: array of string): string;
var
  I: integer;
begin
  Result := Self;
  for I := Low(Strings) to High(Strings) do
  begin
    if Result.TrimLeft.StartsWith(Strings[I]) then
    begin
      Result := SysUtils.TrimLeft(Result);
      Delete(Result, 1, System.Length(Strings[I]));
      if (System.Length(Result) > 0) and (Result.StartsWith(SpaceChar)) then
        Delete(Result, 1, 1);
      Break;
    end;
  end;
end;

function TStringHelperEx.ReplaceTabCharWithSpace: string;
begin
  Result := Self.Replace(TabChar, SpaceChar);
end;

function TStringHelperEx.RemoveSpaceChar: string;
begin
  Result := Self.Replace(SpaceChar, string.empty).Trim;
end;

function TStringHelperEx.RemoveTrailingLineBreak: string;
begin
  Result := Self;
  if (Result.Length >= 2) and (System.Copy(Result, Result.Length - 1, 2) = sLineBreak) then
    Result := System.Copy(Result, 1, Result.Length - 2)
  else if (Result.Length >= 1) and ((Result[Result.Length] = LF) or (Result[Result.Length] = CR)) then
    Result := System.Copy(Result, 1, Result.Length - 1);
end;

function TStringHelperEx.ReplaceLineBreaks(Value: string = BrTag): string;
var
  ResultStr: string;
begin
  ResultStr := StringReplace(Self, sLineBreak, Value, [rfReplaceAll]);
  ResultStr := StringReplace(ResultStr, CR, Value, [rfReplaceAll]);
  ResultStr := StringReplace(ResultStr, LF, Value, [rfReplaceAll]);
  Result := ResultStr;
end;

function TStringHelperEx.DetectTextLineBreak: string;
var
  I: integer;
begin
  Result := LineEnding;

  I := 1;
  while I <= System.Length(Self) do
  begin
    if Self[I] = #13 then
    begin
      if (I < System.Length(Self)) and (Self[I + 1] = #10) then
        Result := #13#10
      else
        Result := #13;
      Exit;
    end;

    if Self[I] = #10 then
    begin
      Result := #10;
      Exit;
    end;

    Inc(I);
  end;
end;

function TStringHelperEx.NormalizeTextLineBreaks(const ALineBreak: string): string;
begin
  Result := StringReplace(Self, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);

  if ALineBreak <> #10 then
    Result := StringReplace(Result, #10, ALineBreak, [rfReplaceAll]);
end;

function TStringHelperEx.TrimLeadingSpaces(MaxSpaces: integer = 1): string;
var
  i, SpaceCount: integer;
begin
  SpaceCount := 0;
  for i := 1 to System.Length(Self) do
  begin
    if (Self[i] = SpaceChar) and (SpaceCount < MaxSpaces) then
      Inc(SpaceCount)
    else
      Break;
  end;
  Result := System.Copy(Self, SpaceCount + 1, System.Length(Self) - SpaceCount);
end;

function TStringHelperEx.TrimTrailingSpaces(MaxSpaces: integer = 1): string;
var
  i, SpaceCount, L: integer;
begin
  SpaceCount := 0;
  L := System.Length(Self);
  for i := L downto 1 do
  begin
    if (Self[i] = SpaceChar) and (SpaceCount < MaxSpaces) then
      Inc(SpaceCount)
    else
      Break;
  end;
  Result := System.Copy(Self, 1, L - SpaceCount);
end;

function TStringHelperEx.AsEncodedUrl: string;
begin
  Result := HTTPEncode(Self);
end;

function TStringHelperEx.IsUTF8Char(CharIndex: integer; FindChar: string = SpaceChar): boolean;
var
  ch: string;
begin
  Result := False;
  if (CharIndex < 1) or (CharIndex > UTF8Length(Self)) then Exit;
  ch := UTF8Copy(Self, CharIndex, 1);
  Result := (ch = FindChar);
end;

function TStringHelperEx.UTF8Lower: string;
begin
  Result := UTF8LowerCase(Self);
end;

function TStringHelperEx.RepeatString(Count: integer): string;
var
  i: integer;
begin
  Result := string.Empty;
  for i := 1 to Count do
    Result := Result + Self;
end;

function TStringHelperEx.ToASCIITextArt(const FontName: string = 'Monospace'; FontSize: integer = 12): string;
var
  bmp: TBitmap;
  x, y: integer;
  line, res: unicodestring;
  col: TColor;
  r, g, b: byte;
  luminance: integer;
  char: boolean;
begin
  if System.Length(Self) > 1024 then exit(Self);

  bmp := TBitmap.Create;
  try
    bmp.Canvas.Font.Name := FontName;
    bmp.Canvas.Font.Size := FontSize;
    bmp.Canvas.Font.Color := clBlack;
    bmp.SetSize(bmp.Canvas.TextWidth(Self), bmp.Canvas.TextHeight(Self));
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    bmp.Canvas.TextRect(Rect(0, 0, bmp.Width, bmp.Height), 0, 0, Self);

    Res := string.Empty;
    for y := 0 to bmp.Height - 1 do
    begin
      line := string.Empty;
      char := False;
      for x := 0 to bmp.Width - 1 do
      begin
        col := bmp.Canvas.Pixels[x, y];
        r := Red(col);
        g := Green(col);
        b := Blue(col);
        luminance := (r + g + b) div 3;

        if luminance < 128 then
        begin
          line := line + #$2593;
          char := True;
        end
        else if luminance < 192 then
        begin
          line := line + #$2592;
          char := True;
        end
        else if luminance < 216 then
        begin
          line := line + #$2591;
          char := True;
        end
        else
        {$IFDEF UNIX}
          line := line + #$2591;
        {$ELSE}
          line := line + #$2003;
        {$ENDIF}
      end;
      if char then
        Res := Res + line + sLineBreak;
    end;
    Result := UTF8Encode(Res);
  finally
    bmp.Free;
  end;
end;

function TStringHelperEx.IsEmail: boolean;
var
  RE: TRegExpr;
  EmailToCheck: string;
begin
  if LowerCase(System.Copy(Self, 1, 7)) = 'mailto:' then
    EmailToCheck := System.Copy(Self, 8, MaxInt)
  else
    EmailToCheck := Self;
  RE := TRegExpr.Create;
  try
    RE.Expression := '^(?i)[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$';
    Result := RE.Exec(EmailToCheck);
  finally
    RE.Free;
  end;
end;

function TStringHelperEx.IsUrlSimilar: boolean;
var
  RE: TRegExpr;
begin
  RE := TRegExpr.Create;
  try
    RE.Expression :=
      '^(?i)' + '(' + '(https?|ftp)://[^\s/$.?#].[^\s]*' + '|' + '.*/.*' + ')$';
    Result := RE.Exec(Self);
  finally
    RE.Free;
  end;
end;

function TStringHelperEx.HasUrlScheme: boolean;
begin
  Result := (Pos('://', Self) > 0) or (Pos('mailto:', LowerCase(Self)) = 1) or (Pos('tel:', LowerCase(Self)) = 1) or
    (Pos('sms:', LowerCase(Self)) = 1);
end;

function TStringHelperEx.RemoveBacktickBlocks: string;
const
  MaxTagLength = 50;
var
  i, Start: integer;
  WordStr: string;
  NewS: string;
  HasRelevantChars: boolean;
begin
  Result := Self;
  HasRelevantChars := Pos('`', Self) > 0;
  if not HasRelevantChars then
    Exit;
  i := 1;
  NewS := string.Empty;
  while i <= System.Length(Self) do
  begin
    if Self[i] = '`' then
    begin
      Start := i;
      Inc(i);
      while (i <= System.Length(Self)) and (Self[i] <> '`') and (i - Start < MaxTagLength) do
      begin
        if Self[i] in [CR, LF] then
          Break;
        Inc(i);
      end;
      if (i <= System.Length(Self)) and (Self[i] = '`') then
      begin
        WordStr := System.Copy(Self, Start, i - Start + 1);
        if (System.Length(WordStr) > 2) and (System.Length(WordStr) <= MaxTagLength) and (Pos(CR, WordStr) = 0) and
          (Pos(LF, WordStr) = 0) then
        begin
          if (System.Length(NewS) > 0) and (NewS[System.Length(NewS)] = SpaceChar) then
            SetLength(NewS, System.Length(NewS) - 1);
          Inc(i);
          Continue;
        end;
      end
      else if i > System.Length(Self) then
      begin
        NewS := NewS + System.Copy(Self, Start, System.Length(Self) - Start + 1);
        Break;
      end;
    end;
    if i <= System.Length(Self) then
      NewS := NewS + Self[i];
    Inc(i);
  end;
  Result := NewS;
end;

function TStringHelperEx.SubStringBeforeColon: string;
var
  p: integer;
begin
  p := Pos(':', Self);
  if p > 0 then
    Result := System.Copy(Self, 1, p - 1)
  else
    Result := Self;
end;

procedure TStringHelperEx.SplitStringByComment(out StartPart, EndPart: string);
var
  PosCommentStart: integer;
begin
  StartPart := string.Empty;
  EndPart := string.Empty;
  PosCommentStart := Pos('//', Self);
  if PosCommentStart > 0 then
  begin
    StartPart := SysUtils.Trim(System.Copy(Self, 1, PosCommentStart - 1));
    EndPart := SysUtils.Trim(System.Copy(Self, PosCommentStart + 2, MaxInt));
  end
  else
    StartPart := SysUtils.Trim(Self);
end;

function TStringHelperEx.SplitIntoTwoParts(const SplitChars: string; Reverse: boolean = False): TStringArray;
var
  PosSplit: integer;
  Part1: string = '';
  Part2: string = '';
begin
  Result := nil;

  // Find the split position either from start or end
  if Reverse then
    PosSplit := RPos(SplitChars, Self)
  else
    PosSplit := Pos(SplitChars, Self);

  if PosSplit > 0 then
  begin
    // Extract and trim both parts around the split string
    Part1 := SysUtils.Trim(System.Copy(Self, 1, PosSplit - 1));
    Part2 := SysUtils.Trim(System.Copy(Self, PosSplit + System.Length(SplitChars), MaxInt));
    SetLength(Result, 2);
    Result[0] := Part1;
    Result[1] := Part2;
  end
  else
  begin
    // No split found, return the whole trimmed string as a single element
    SetLength(Result, 1);
    Result[0] := SysUtils.Trim(Self);
  end;
end;

function TStringHelperEx.MaskTextWithBullets(ACanvas: TCanvas; const ALineEnding: string): string;
var
  Lines: TStringList;
  i, Count: integer;
  Bullet, Line: string;
begin
  Result := '';
  Lines := TStringList.Create;
  try
    // Split text into separate lines
    Lines.Text := Self;
    Bullet := #$2022 + ' '; // Unicode bullet with space

    for i := 0 to Lines.Count - 1 do
    begin
      Line := Lines[i];
      if SysUtils.Trim(Line) <> string.Empty then
      begin
        // Calculate how many bullets fit in the width of this line
        Count := ACanvas.TextWidth(Line) div ACanvas.TextWidth(Bullet);
        if Count < 1 then Count := 1; // always at least one bullet
        Line := Bullet.RepeatString(Count);
      end;
      // Restore line breaks
      if Result = string.Empty then
        Result := Line
      else
        Result := Result + ALineEnding + Line;  // Use string directly
    end;
  finally
    Lines.Free;
  end;
end;

function TStringHelperEx.DeleteFirstChar(const Ch: char): string;
begin
  if (Self <> string.Empty) and (Self[1] = Ch) then
    Result := System.Copy(Self, 2, MaxInt)
  else
    Result := Self;
end;

function TStringHelperEx.RemoveFirstSubstring(const SubStr: string; Reverse: boolean = False): string;
var
  Position, I: integer;
begin
  Result := Self;
  if SubStr = string.Empty then
    Exit;
  if not Reverse then
  begin
    Position := Pos(SubStr, Self);
    if Position > 0 then
      Result := System.Copy(Self, 1, Position - 1) + System.Copy(Self, Position + System.Length(SubStr), MaxInt);
  end
  else
  begin
    Position := 0;
    for I := System.Length(Self) - System.Length(SubStr) + 1 downto 1 do
    begin
      if System.Copy(Self, I, System.Length(SubStr)) = SubStr then
      begin
        Position := I;
        Break;
      end;
    end;
    if Position > 0 then
      Result := System.Copy(Self, 1, Position - 1) + System.Copy(Self, Position + System.Length(SubStr), MaxInt);
  end;
end;

function TStringHelperEx.ApplyCombiningChar(const ACombiningChar: string = #$0335): string;
var
  I, Len: integer;
  Ch: string;
begin
  Result := string.Empty;
  Len := UTF8Length(Self);
  for I := 1 to Len do
  begin
    Ch := UTF8Copy(Self, I, 1);
    Result := Result + Ch;
    if (Ch <> LF) and (Ch <> CR) then
      Result := Result + ACombiningChar;
  end;
end;

procedure TStringHelperEx.AddIndent(IndentLevel: integer; Factor: integer = 2);
begin
  Self := StringOfChar(SpaceChar, IndentLevel * Factor) + Self;
end;

function TStringHelperEx.ExtractIndent(out AIndentLevel: integer): string;
var
  i: integer;
begin
  AIndentLevel := 0;
  i := 1;
  while (i + 1 <= System.Length(Self)) and (Self[i] = SpaceChar) and (Self[i + 1] = SpaceChar) do
  begin
    Inc(AIndentLevel);
    Inc(i, 2);
  end;
  Result := System.Copy(Self, i, System.Length(Self) - i + 1);
end;

function TStringHelperEx.GetLeadingWhitespace: string;
var
  i: integer;
begin
  i := 1;
  while (i <= System.Length(Self)) and (Self[i] in [#9, #10, #13, #32]) do
    Inc(i);
  Result := System.Copy(Self, 1, i - 1);
end;

function TStringHelperEx.GetTrailingWhitespace: string;
var
  i: integer;
begin
  i := System.Length(Self);
  while (i >= 1) and (Self[i] in [#9, #10, #13, #32]) do
    Dec(i);
  Result := System.Copy(Self, i + 1, MaxInt);
end;

function TStringHelperEx.PreserveIndentation(const Source: string): string;
begin
  // Trim removes all #0..#32 from both ends, exactly what we need
  Result := Source.GetLeadingWhitespace + Self.Trim + Source.GetTrailingWhitespace;
end;

function TStringHelperEx.ReplaceAll(const OldPattern, NewPattern: string; IgnoreCase: boolean = False): string;
var
  SearchStr, SearchPattern: string;
  P, OldLen, Offset, SearchLen: integer;
begin
  Result := Self;
  if OldPattern = '' then Exit;
  OldLen := System.Length(OldPattern);

  if IgnoreCase then
  begin
    SearchStr := LowerCase(Result);
    SearchPattern := LowerCase(OldPattern);
  end
  else
  begin
    SearchStr := Result;
    SearchPattern := OldPattern;
  end;

  Offset := 1;
  SearchLen := System.Length(SearchStr) - Offset + 1;
  if SearchLen > 0 then
    P := Pos(SearchPattern, System.Copy(SearchStr, Offset, SearchLen))
  else
    P := 0;

  while P > 0 do
  begin
    P := P + Offset - 1;
    Delete(Result, P, OldLen);
    System.Insert(NewPattern, Result, P);

    Offset := P + System.Length(NewPattern);

    if IgnoreCase then
      SearchStr := LowerCase(Result)
    else
      SearchStr := Result;

    SearchLen := System.Length(SearchStr) - Offset + 1;
    if SearchLen > 0 then
      P := Pos(SearchPattern, System.Copy(SearchStr, Offset, SearchLen))
    else
      P := 0;
  end;
end;

function TStringHelperEx.NormalizeTerminalText: string;
var
  I, L, SrcLen, DstPos: SizeInt;
  Code: cardinal;
  Replacement: string;
  Buffer: rawbytestring = '';
  Changed, Handled: boolean;

  function ReadCodePoint(AIndex: SizeInt; out ACode: cardinal; out ACount: SizeInt): boolean;
  var
    B1, B2, B3, B4: byte;
  begin
    Result := False;
    ACode := 0;
    ACount := 1;

    B1 := Ord(Self[AIndex]);

    if B1 < $80 then
    begin
      ACode := B1;
      Exit(True);
    end;

    if (B1 >= $C2) and (B1 <= $DF) then
      ACount := 2
    else if (B1 >= $E0) and (B1 <= $EF) then
      ACount := 3
    else if (B1 >= $F0) and (B1 <= $F4) then
      ACount := 4
    else
      Exit;

    if AIndex + ACount - 1 > L then
    begin
      ACount := 1;
      Exit;
    end;

    B2 := Ord(Self[AIndex + 1]);

    if (B2 and $C0) <> $80 then
    begin
      ACount := 1;
      Exit;
    end;

    if ACount >= 3 then
    begin
      B3 := Ord(Self[AIndex + 2]);

      if (B3 and $C0) <> $80 then
      begin
        ACount := 1;
        Exit;
      end;
    end
    else
      B3 := 0;

    if ACount = 4 then
    begin
      B4 := Ord(Self[AIndex + 3]);

      if (B4 and $C0) <> $80 then
      begin
        ACount := 1;
        Exit;
      end;
    end
    else
      B4 := 0;

    // Reject overlong sequences, surrogates and invalid Unicode values
    if (B1 = $E0) and (B2 < $A0) then
    begin
      ACount := 1;
      Exit;
    end;

    if (B1 = $ED) and (B2 > $9F) then
    begin
      ACount := 1;
      Exit;
    end;

    if (B1 = $F0) and (B2 < $90) then
    begin
      ACount := 1;
      Exit;
    end;

    if (B1 = $F4) and (B2 > $8F) then
    begin
      ACount := 1;
      Exit;
    end;

    case ACount of
      2:
        ACode := ((B1 and $1F) shl 6) or (B2 and $3F);
      3:
        ACode := ((B1 and $0F) shl 12) or ((B2 and $3F) shl 6) or (B3 and $3F);
      4:
        ACode := ((B1 and $07) shl 18) or ((B2 and $3F) shl 12) or ((B3 and $3F) shl 6) or (B4 and $3F);
      else
        ;
    end;

    Result := True;
  end;

  function IsControlCode(ACode: cardinal): boolean;
  begin
    Result :=
      ((ACode < $20) and not (ACode in [$09, $0A, $0D])) or ((ACode >= $7F) and (ACode <= $9F));
  end;

  function GetReplacement(ACode: cardinal; out AReplacement: string): boolean;
  begin
    Result := True;
    AReplacement := string.Empty;

    case ACode of
      // Normalize whitespace
      $00A0,
      $2000..$200A,
      $2028..$2029,
      $202F,
      $205F,
      $3000:
        AReplacement := ' ';

      // Normalize dashes and minus signs
      $2010..$2015,
      $2212,
      $FE58,
      $FE63,
      $FF0D:
        AReplacement := '-';

      // Normalize single quotes
      $2018..$201B:
        AReplacement := '''';

      // Normalize double quotes
      $201C..$201F:
        AReplacement := '"';

      // Normalize ellipsis
      $2026:
        AReplacement := '...';

      // Preserve simple textual representations of symbols
      $00A9:
        AReplacement := '(C)';
      $00AE:
        AReplacement := '(R)';

      // Remove invisible and formatting characters
      $00AD,
      $034F,
      $061C,
      $180E,
      $200B,
      $202A..$202E,
      $2060..$2064,
      $2066..$2069,
      $FEFF,
      $FFF9..$FFFB:
        AReplacement := string.Empty;

      // Normalize common arrows
      $2190:
        AReplacement := '<-';
      $2191:
        AReplacement := '^';
      $2192:
        AReplacement := '->';
      $2193:
        AReplacement := 'v';
      $2194:
        AReplacement := '<->';
      $21D0:
        AReplacement := '<=';
      $21D2:
        AReplacement := '=>';
      $21D4:
        AReplacement := '<->';

      // Normalize check and cross marks
      $2713, $2714:
        AReplacement := '[+]';
      $2717, $2718:
        AReplacement := '[x]';

      else
        Result := False;
    end;
  end;

  function ReadAnsiSequence(AIndex: SizeInt; out ACount: SizeInt): boolean;
  var
    J: SizeInt;
    C: byte;
  begin
    Result := False;
    ACount := 0;

    if (AIndex + 1 > L) or (Ord(Self[AIndex]) <> $1B) then
      Exit;

    C := Ord(Self[AIndex + 1]);

    // CSI sequences: ESC [ ... final byte
    if C = Ord('[') then
    begin
      J := AIndex + 2;

      while J <= L do
      begin
        C := Ord(Self[J]);

        if (C >= $40) and (C <= $7E) then
        begin
          ACount := J - AIndex + 1;
          Exit(True);
        end;

        if (C < $20) or (C > $3F) then
          Exit;

        Inc(J);
      end;

      Exit;
    end;

    // OSC sequences: ESC ] ... BEL or ESC \
    if C = Ord(']') then
    begin
      J := AIndex + 2;

      while J <= L do
      begin
        C := Ord(Self[J]);

        if C = $07 then
        begin
          ACount := J - AIndex + 1;
          Exit(True);
        end;

        if (C = $1B) and (J < L) and (Self[J + 1] = '\') then
        begin
          ACount := J - AIndex + 2;
          Exit(True);
        end;

        Inc(J);
      end;

      Exit;
    end;

    // Other two-character escape sequences
    if C in [$40..$5F, $60..$7E] then
    begin
      ACount := 2;
      Exit(True);
    end;
  end;

begin
  Result := Self;
  L := System.Length(Self);

  if L = 0 then
    Exit;

  // Check whether normalization is needed
  Changed := False;
  I := 1;

  while I <= L do
  begin
    if ReadAnsiSequence(I, SrcLen) then
    begin
      Inc(I, SrcLen);
      Continue;
    end;

    if not ReadCodePoint(I, Code, SrcLen) then
    begin
      Changed := True;
      Break;
    end;

    if IsControlCode(Code) then
    begin
      Changed := True;
      Break;
    end;

    if GetReplacement(Code, Replacement) then
    begin
      Changed := True;
      Break;
    end;

    Inc(I, SrcLen);
  end;

  if not Changed then
    Exit;

  // Allocate the output buffer once
  if L > High(SizeInt) div 3 then
    Exit;

  SetLength(Buffer, L * 3);
  I := 1;
  DstPos := 1;

  while I <= L do
  begin
    // Preserve ANSI escape sequences unchanged
    if ReadAnsiSequence(I, SrcLen) then
    begin
      Move(Self[I], Buffer[DstPos], SrcLen);
      Inc(DstPos, SrcLen);
      Inc(I, SrcLen);
      Continue;
    end;

    if not ReadCodePoint(I, Code, SrcLen) then
    begin
      // Skip invalid UTF-8 bytes
      Inc(I, SrcLen);
      Continue;
    end;

    if IsControlCode(Code) then
    begin
      Inc(I, SrcLen);
      Continue;
    end;

    Handled := GetReplacement(Code, Replacement);

    if Handled then
    begin
      if Replacement <> string.Empty then
      begin
        Move(Replacement[1], Buffer[DstPos],
          System.Length(Replacement));
        Inc(DstPos, System.Length(Replacement));
      end;
    end
    else
    begin
      Move(Self[I], Buffer[DstPos], SrcLen);
      Inc(DstPos, SrcLen);
    end;

    Inc(I, SrcLen);
  end;

  SetLength(Buffer, DstPos - 1);
  Result := string(Buffer);
end;

function TStringHelperEx.DecodeHtmlEntity: string;
var
  Code: integer;
  Hex: string;
begin
  Result := '';
  // A valid entity must start with '&' and end with ';'
  if (System.Length(Self) < 2) or (Self[1] <> '&') or (Self[System.Length(Self)] <> ';') then
    Exit;

  // Numeric decimal entity: &#DEC;
  if (System.Length(Self) > 3) and (Self[2] = '#') and (Self[3] <> 'x') then
  begin
    if TryStrToInt(System.Copy(Self, 3, System.Length(Self) - 3), Code) and (Code >= 0) then
      Result := Chr(Code);
    Exit;
  end;

  // Numeric hex entity: &#xHEX;
  if (System.Length(Self) > 4) and (Self[2] = '#') and (Self[3] = 'x') then
  begin
    Hex := System.Copy(Self, 4, System.Length(Self) - 4);
    if (Hex <> '') and TryStrToInt('$' + Hex, Code) and (Code >= 0) then
      Result := Chr(Code);
    Exit;
  end;

  // Decode common named HTML entities
  if Self = '&lt;' then
    Result := '<'
  else if Self = '&gt;' then
    Result := '>'
  else if Self = '&amp;' then
    Result := '&'
  else if Self = '&quot;' then
    Result := '"'
  else if Self = '&apos;' then
    Result := ''''
  else if Self = '&nbsp;' then
    Result := Chr(160);
end;

function TStringHelperEx.HtmlEncode: string;
begin
  Result := Self;
  if Result = '' then Exit;
  // Order matters: & must be first to avoid double encoding
  Result := Result.ReplaceAll('&', '&amp;', False);
  Result := Result.ReplaceAll('<', '&lt;', False);
  Result := Result.ReplaceAll('>', '&gt;', False);
  Result := Result.ReplaceAll('"', '&quot;', False);
  Result := Result.ReplaceAll('''', '&#39;', False);
end;

function TStringHelperEx.HtmlDecode: string;
begin
  Result := Self;
  if Result = '' then Exit;
  Result := Result.ReplaceAll('&lt;', '<', False);
  Result := Result.ReplaceAll('&gt;', '>', False);
  Result := Result.ReplaceAll('&quot;', '"', False);
  Result := Result.ReplaceAll('&#39;', '''', False);
  Result := Result.ReplaceAll('&amp;', '&', False); // last to avoid double decoding
end;

function TStringHelperEx.UrlEncode: string;
const
  HEX = '0123456789ABCDEF';
var
  I, P: integer;
  C: byte;
begin
  Result := string.Empty;
  SetLength(Result, System.Length(Self) * 3);
  P := 1;

  for I := 1 to System.Length(Self) do
  begin
    C := byte(Self[I]);

    if ((C >= Ord('a')) and (C <= Ord('z'))) or ((C >= Ord('A')) and (C <= Ord('Z'))) or
      ((C >= Ord('0')) and (C <= Ord('9'))) or (C in [Ord('-'), Ord('_'), Ord('.'), Ord('~')]) then
    begin
      Result[P] := char(C);
      Inc(P);
    end
    else
    begin
      Result[P] := '%';
      Result[P + 1] := HEX[(C shr 4) + 1];
      Result[P + 2] := HEX[(C and $0F) + 1];
      Inc(P, 3);
    end;
  end;

  SetLength(Result, P - 1);
end;

function TStringHelperEx.UrlDecode: string;
var
  i: integer;
  HexStr: string;
  Code: integer;
begin
  Result := '';
  i := 1;
  while i <= System.Length(Self) do
  begin
    if (Self[i] = '%') and (i + 2 <= System.Length(Self)) then
    begin
      HexStr := '$' + System.Copy(Self, i + 1, 2);
      if TryStrToInt(HexStr, Code) then
      begin
        Result := Result + Chr(Code);
        Inc(i, 3);
        Continue;
      end;
    end;
    Result := Result + Self[i];
    Inc(i);
  end;
end;

function TStringHelperEx.RegexReplace(const Pattern, Replacement: string): string;
var
  RegExpr: TRegExpr;
begin
  RegExpr := TRegExpr.Create;
  try
    RegExpr.Expression := Pattern;
    RegExpr.ModifierI := True;
    Result := RegExpr.Replace(Self, Replacement, True);
  finally
    RegExpr.Free;
  end;
end;

function TStringHelperEx.RegexMatch(const Pattern: string): boolean;
var
  RegExpr: TRegExpr;
begin
  RegExpr := TRegExpr.Create;
  try
    RegExpr.Expression := Pattern;
    RegExpr.ModifierI := True;
    Result := RegExpr.Exec(Self);
  finally
    RegExpr.Free;
  end;
end;

function TStringHelperEx.ExtractBetween(const StartMarker, EndMarker: string): string;
var
  StartPos, EndPos: integer;
begin
  Result := '';
  StartPos := Pos(StartMarker, Self);
  if StartPos = 0 then Exit;
  StartPos := StartPos + System.Length(StartMarker);
  EndPos := Pos(EndMarker, System.Copy(Self, StartPos, MaxInt));
  if EndPos = 0 then Exit;
  Result := System.Copy(Self, StartPos, EndPos - 1);
end;

function TStringHelperEx.IsEscapedBackslash(Index: integer): boolean;
var
  Count: integer = 0;
  i: integer = 0;
begin
  Result := False;
  i := Index - 1;
  while (i >= 1) and (Self[i] = '\') do
  begin
    Inc(Count);
    Dec(i);
  end;
  Result := Odd(Count);
end;

function TStringHelperEx.EqualNormalized(const AValue: string; ACaseSensitive: boolean = True): boolean;
var
  S1, S2: string;
begin
  S1 := StringReplace(Self, #13#10, #10, [rfReplaceAll]);
  S1 := StringReplace(S1, #13, #10, [rfReplaceAll]);

  S2 := StringReplace(AValue, #13#10, #10, [rfReplaceAll]);
  S2 := StringReplace(S2, #13, #10, [rfReplaceAll]);

  if ACaseSensitive then
    Result := S1 = S2
  else
    Result := SameText(S1, S2);
end;

function TStringHelperEx.DecodeNumericEntities: string;
var
  I, EndPos, Code: integer;
  Hex: boolean;
  NumStr: string;
begin
  Result := '';
  I := 1;
  while I <= System.Length(Self) do
  begin
    if (Self[I] = '&') and (I < System.Length(Self)) and (Self[I + 1] = '#') then
    begin
      EndPos := PosFrom(';', Self, I + 2);
      if (EndPos > 0) and (EndPos - I <= 10) then
      begin
        NumStr := System.Copy(Self, I + 2, EndPos - I - 2);
        Hex := False;
        if (System.Length(NumStr) > 0) and ((NumStr[1] = 'x') or (NumStr[1] = 'X')) then
        begin
          Hex := True;
          Delete(NumStr, 1, 1);
        end;
        if Hex then
          Code := StrToIntDef('$' + NumStr, -1)
        else
          Code := StrToIntDef(NumStr, -1);
        if (Code > 0) and (Code < $110000) then
        begin
          if Code < $80 then
            Result := Result + Chr(Code)
          else if Code < $800 then
            Result := Result + Chr($C0 or (Code shr 6)) + Chr($80 or (Code and $3F))
          else if Code < $10000 then
            Result := Result + Chr($E0 or (Code shr 12)) + Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F))
          else
            Result := Result + Chr($F0 or (Code shr 18)) + Chr($80 or ((Code shr 12) and $3F)) +
              Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F));
          I := EndPos + 1;
          Continue;
        end;
      end;
    end;
    Result := Result + Self[I];
    Inc(I);
  end;
end;

function TStringHelperEx.StripHtmlTags: string;
var
  I: integer;
  LowerHtml: string;
  InSkip: boolean;

// Skips the current element until its closing tag
  function SkipUntilClosing(const AOpenTag, ACloseTag: string): boolean;
  var
    ClosePos, EndPos: integer;
  begin
    Result := False;
    if System.Copy(LowerHtml, I, System.Length(AOpenTag)) <> AOpenTag then
      Exit;
    ClosePos := PosFrom(ACloseTag, LowerHtml, I);
    if ClosePos = 0 then
      Exit;
    EndPos := PosFrom('>', Self, ClosePos);
    if EndPos = 0 then
      EndPos := System.Length(Self);
    I := EndPos + 1;
    Result := True;
  end;

  // Ensures Result ends with a newline before appending more text
  procedure EnsureNewline;
  begin
    if (Result <> '') and (Result[System.Length(Result)] <> #10) then
      Result := Result + #10;
  end;

var
  TagEnd: integer;
  IsBrTag, IsBlockTag: boolean;
begin
  Result := '';
  LowerHtml := LowerCase(Self);
  I := 1;
  InSkip := False;
  while I <= System.Length(Self) do
  begin
    if Self[I] = '<' then
    begin
      InSkip := SkipUntilClosing('<script', '</script');
      if InSkip then
        Continue;
      InSkip := SkipUntilClosing('<style', '</style');
      if InSkip then
        Continue;

      // Classify block-level tags that should become newlines
      TagEnd := PosFrom('>', Self, I);
      IsBrTag := (System.Copy(LowerHtml, I, 3) = '<br') and (TagEnd > 0);
      IsBlockTag := (System.Copy(LowerHtml, I, 2) = '<p') or (System.Copy(LowerHtml, I, 3) = '</p') or
        (System.Copy(LowerHtml, I, 4) = '<div') or (System.Copy(LowerHtml, I, 5) = '</div') or
        (System.Copy(LowerHtml, I, 3) = '<li') or (System.Copy(LowerHtml, I, 4) = '</li') or
        (System.Copy(LowerHtml, I, 2) = '<h1') or (System.Copy(LowerHtml, I, 3) = '</h1') or
        (System.Copy(LowerHtml, I, 2) = '<h2') or (System.Copy(LowerHtml, I, 3) = '</h2') or
        (System.Copy(LowerHtml, I, 2) = '<h3') or (System.Copy(LowerHtml, I, 3) = '</h3') or
        (System.Copy(LowerHtml, I, 4) = '<ul>') or (System.Copy(LowerHtml, I, 5) = '</ul>') or
        (System.Copy(LowerHtml, I, 4) = '<ol>') or (System.Copy(LowerHtml, I, 5) = '</ol>');
      if IsBrTag then
        EnsureNewline
      else if IsBlockTag then
      begin
        EnsureNewline;

        // Opening tags like <p class=...> are safe to skip
        if TagEnd > 0 then
        begin
          I := TagEnd + 1;
          Continue;
        end;
      end;
      if TagEnd > 0 then
      begin
        I := TagEnd + 1;
        Continue;
      end;
    end;
    Result := Result + Self[I];
    Inc(I);
  end;

  // Normalize line endings, keep newlines
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);

  // Collapse runs of spaces and tabs only, newlines stay intact
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  while Pos(#9, Result) > 0 do
    Result := StringReplace(Result, #9, ' ', [rfReplaceAll]);

  // Collapse repeated blank lines
  while Pos(#10#10#10, Result) > 0 do
    Result := StringReplace(Result, #10#10#10, #10#10, [rfReplaceAll]);

  // Decode numeric entities before named ones
  Result := Result.DecodeNumericEntities;

  // Decode common named entities
  Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&#39;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&apos;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&nbsp;', ' ', [rfReplaceAll]);

  // Normalize whitespace around line breaks
  Result := StringReplace(Result, #9, ' ', [rfReplaceAll]);

  while Pos(' ' + #10, Result) > 0 do
    Result := StringReplace(Result, ' ' + #10, #10, [rfReplaceAll]);

  while Pos(#10 + ' ', Result) > 0 do
    Result := StringReplace(Result, #10 + ' ', #10, [rfReplaceAll]);

  // Collapse repeated blank lines
  while Pos(#10#10#10, Result) > 0 do
    Result := StringReplace(Result, #10#10#10, #10#10, [rfReplaceAll]);

  Result := SysUtils.Trim(Result);
end;

function TStringHelperEx.Preview(MaxLength: integer; FormatJson: boolean = True; NormalizeLineBreaks: boolean = True;
  NormalizeTabs: boolean = True): string;
var
  TextLength, LeftLength, RightLength: integer;
  Data: TJSONData;
  JsonValue: TJSONData;
  IsJsonText: boolean;
begin
  Result := Self;
  IsJsonText := FormatJson and Self.IsJson;

  // Format valid JSON and extract content or context when available
  if IsJsonText then
  begin
    Data := nil;
    JsonValue := nil;
    try
      try
        Data := GetJSON(Self);

        if Data.JSONType = jtObject then
        begin
          JsonValue := TJSONObject(Data).Find('content');

          if not Assigned(JsonValue) then
            JsonValue := TJSONObject(Data).Find('context');
        end;

        if Assigned(JsonValue) and (JsonValue.JSONType = jtString) then
          Result := JsonValue.AsString
        else
          Result := Data.FormatJSON([], 2);
      except
        Result := Self;
        IsJsonText := False;
      end;
    finally
      Data.Free;
    end;
  end;

  // Normalize line breaks
  if NormalizeLineBreaks then
  begin
    Result := StringReplace(Result, '\r\n', #10, [rfReplaceAll]);
    Result := StringReplace(Result, '\r', #10, [rfReplaceAll]);
    Result := StringReplace(Result, '\n', #10, [rfReplaceAll]);
    Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
    Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
    Result := StringReplace(Result, #10, LineEnding, [rfReplaceAll]);

    // Normalize tabs when requested
    if NormalizeTabs then
      Result := StringReplace(Result, #9, ' ', [rfReplaceAll]);

    // Remove whitespace around line breaks
    while Pos(' ' + LineEnding, Result) > 0 do
      Result := StringReplace(Result, ' ' + LineEnding, LineEnding, [rfReplaceAll]);

    while Pos(LineEnding + ' ', Result) > 0 do
      Result := StringReplace(Result, LineEnding + ' ', LineEnding, [rfReplaceAll]);

    // Collapse repeated blank lines
    while Pos(LineEnding + LineEnding + LineEnding, Result) > 0 do
      Result := StringReplace(Result, LineEnding + LineEnding + LineEnding, LineEnding + LineEnding, [rfReplaceAll]);
  end;

  TextLength := UTF8Length(Result);

  if (MaxLength = 0) or (TextLength <= MaxLength) then
    Exit;

  // Split the available preview length evenly around the ellipsis
  LeftLength := (MaxLength - 3) div 2;
  RightLength := MaxLength - 3 - LeftLength;

  if Pos(LineEnding, Result) > 0 then
    Result := UTF8Copy(Result, 1, LeftLength) + LineEnding + '...' + LineEnding + UTF8Copy(Result, TextLength -
      RightLength + 1, RightLength)
  else
    Result := UTF8Copy(Result, 1, LeftLength) + '...' + UTF8Copy(Result, TextLength - RightLength + 1, RightLength);
end;

{%EndRegion}

{%Region -fold RawByteStringHelper}

function TRawByteStringHelper.IsValidUTF8: boolean;
var
  I, N, J: SizeInt;
  B, B2: byte;
begin
  Result := False;
  I := 1;

  while I <= Length(Self) do
  begin
    B := Ord(Self[I]);

    if B <= $7F then
      N := 1
    else if (B >= $C2) and (B <= $DF) then
      N := 2
    else if (B >= $E0) and (B <= $EF) then
      N := 3
    else if (B >= $F0) and (B <= $F4) then
      N := 4
    else
      Exit;

    if I + N - 1 > Length(Self) then
      Exit;

    for J := 1 to N - 1 do
    begin
      B2 := Ord(Self[I + J]);

      if (B2 and $C0) <> $80 then
        Exit;

      if (J = 1) and (((B = $E0) and (B2 < $A0)) or ((B = $ED) and (B2 >= $A0)) or ((B = $F0) and (B2 < $90)) or
        ((B = $F4) and (B2 > $8F))) then
        Exit;
    end;

    Inc(I, N);
  end;

  Result := True;
end;

function TRawByteStringHelper.IsPathAbsolute: boolean;
begin
  {$IFDEF WINDOWS}
  if (System.Length(Self) >= 2) and (Self[2] = ':') then
    Exit(True);
  {$ENDIF}
  Result := (System.Length(Self) >= 1) and ((Self[1] = PathDelim) or (Self[1] = '/'));
end;

function TRawByteStringHelper.Utf8PrevPos(APos: integer): integer;
begin
  Result := APos - 1;
  while (Result > 0) and ((byte(Self[Result + 1]) and $C0) = $80) do
    Dec(Result);
end;

function TRawByteStringHelper.Utf8NextPos(APos: integer): integer;
var
  C: byte;
begin
  if (APos < 1) or (APos > System.Length(Self)) then
    Exit(APos);
  C := byte(Self[APos]);
  if C < $80 then Exit(APos + 1);
  if C < $E0 then Exit(APos + 2);
  if C < $F0 then Exit(APos + 3);
  Result := APos + 4;
end;

function TRawByteStringHelper.Utf8CharCount: integer;
var
  I: integer;
begin
  Result := 0;
  I := 1;
  while I <= System.Length(Self) do
  begin
    I := Self.Utf8NextPos(I);
    Inc(Result);
  end;
end;

{%EndRegion}

{%Region -fold CaptionHelper}

function TCaptionHelper.Replace(const Old, New: string): TCaption;
begin
  Result := TCaption(string(Self).Replace(Old, New));
end;

function TCaptionHelper.EqualNormalized(const AValue: string): boolean;
begin
  Result := string(Self).EqualNormalized(AValue);
end;

{%EndRegion}

end.
