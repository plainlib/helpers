//-----------------------------------------------------------------------------------
//  Helpers Package © 2026 by Alexander Tverskoy
//  Licensed under the MIT License
//  You may obtain a copy of the License at https://opensource.org/licenses/MIT
//-----------------------------------------------------------------------------------

unit OSUtils;

{$mode ObjFPC}{$H+}
{$codepage utf8}

{$IFDEF DARWIN}
{$modeswitch objectivec2}
{$ENDIF}

interface

uses
  Classes,
  Forms,
  Controls,
  SysUtils,
  Graphics,
  Math,
  DateUtils,
  LCLIntf,
  LCLType,
  LazUTF8,
  PasZLib,
  Zipper,
  Process,
  Dialogs,
  FileUtil,
  {$IFDEF WINDOWS}
  Windows,
  Registry,
  {$ENDIF}
  {$IFDEF Linux}
  Unix,
  {$ENDIF}
  {$IFDEF MacOS}
  MacOSAll,
  CocoaAll,
  CocoaUtils,
  {$ENDIF}
  fpjson,
  jsonparser;

type
  TOS = class
  public

    // Sets a custom cursor from resources to the given control
    class function SetCursorTo(Control: TControl; const ResName: string; CursorIndex: integer = 1001): boolean; static;

    // Applies a small icon to the form while preserving the big taskbar icon
    class procedure SetFormSmallIcon(AForm: TForm; const AIcon: TIcon);

    // Registers a file type icon and association for the given extension
    class function SetFileTypeIcon(const Ext: string; IconIndex: integer): boolean; static;

    // Brings the form to front without stealing focus from other apps
    class procedure BringToFrontNoFocus(AForm: TForm); static;

    // Returns True when the running Windows version is greater or equal to
    // the given major.minor pair. Always returns False on other platforms.
    class function IsWindowsVersionAtLeast(AMajor, AMinor: integer): boolean;

    // The Windows Spell Checker API (ISpellCheckerFactory) requires Windows 8.
    class function IsWindows8OrLater: boolean;

    // Checks whether the OS is Windows 7
    class function IsWindows7: boolean; static;

    // Checks whether the OS is Windows 11
    class function IsWindows11: boolean; static;

    // Returns tick count with fallback for older Windows versions
    class function GetTickCountXp: DWORD; static;

    // Sleeps while processing pending messages in the message queue
    class procedure SleepBusy(MS: integer); static;

    // Loops a given number of times, sleeping and processing messages
    class procedure SleepLoop(ALoop: integer = 0; ASleep: integer = 0; AProcessMessages: boolean = True); static;

    // Returns a random integer with the specified number of digits
    class function GetRandom(ALength: integer): int64; static;

    // Fills the list with files matching any of the given masks in a directory
    class procedure FindFilesByMasks(const Directory: string; const Masks: array of string; TempFiles: TStringList);

    // Checks whether a byte buffer ends with a line break character
    class function BufferEndsWithLineBreak(const Buffer: TBytes): boolean;

    // Checks whether a file ends with a line break character
    class function FileEndsWithLineBreak(const FileName: string): boolean;

    // Loads the entire file content into a byte array
    class function LoadFileAsBytes(const FileName: string): TBytes;

    // Detects the current console code page encoding
    class function GetConsoleEncoding: string;

    // Determines whether the app runs in portable mode near the exe
    class function IsPortable(const SettingsFile: string = 'form_settings.json'): boolean;

    // Returns the directory where settings should be stored
    class function GetSettingsDirectory(const AppName: string; const FileName: string = '';
      const SettingsFile: string = 'form_settings.json'): string;

    // Writes a timestamped message to the application log file
    class procedure Log(const AppName, Msg: string; const LogFileName: string = 'exception.log');

    // Formats exception details and stack trace into a string
    class function GetExceptionStackTrace(E: Exception): string;

    // Compresses a memory stream using zlib with the given level
    class function CompressMemoryStream(InputStream: TMemoryStream; ALevel: integer = Z_DEFAULT_COMPRESSION): TMemoryStream;

    // Decompresses a memory stream previously compressed by CompressMemoryStream
    class function DecompressMemoryStream(InputStream: TMemoryStream): TMemoryStream;

    // Packs the entire input stream into a zip archive written to AArchiveFileName.
    // The archive contains a single entry named AEntryName.
    class function ZipStreamToFile(const AInputStream: TStream; const AArchiveFileName, AEntryName: string): boolean;

    // Extracts a single named entry from a zip archive into a new memory stream.
    // Returns False if the archive cannot be read or the entry is missing.
    class function UnZipFileToStream(const AArchiveFileName, AEntryName: string; out AOutputStream: TMemoryStream): boolean;

    // Extracts every entry whose extension matches AExtensionFilter into AList.
    // Each item name is the entry name, and AList.Objects[i] holds a
    // TMemoryStream with the entry content. The caller owns the streams.
    class function UnZipFileToList(const AArchiveFileName, AExtensionFilter: string; AList: TStrings): boolean;

    // Packs every stream from AList into a single zip archive. AList items
    // are used as entry names and AList.Objects[i] must be a TStream.
    class function ZipListToFile(AList: TStrings; const AArchiveFileName: string): boolean;

    // Forces the given window to become the foreground window
    class procedure ForceForegroundWindow(hWnd: THandle);

    // Restarts the application by launching a new instance and terminating
    class procedure ForceRestartApp;

    // Opens the file in the system file manager with the file selected
    class procedure ShowFileInExplorer(const AFileName: string);

    // Opens the file with the default program associated with its type
    class function OpenFile(const AFileName: string): boolean;

    // Opens a file with the default plain text editor
    class function OpenFileAsText(const AFileName: string): boolean;

    // Returns the current UTC timestamp in milliseconds
    class function GetTimestamp: int64; static;

    // Returns a timestamp string modified by the count of i characters
    class function GetTimestampMod(const SourceText: string): string;

    // Flashes the taskbar button of the given form until it gains focus;
    // does nothing on non-Windows platforms or when the app is already active
    class procedure FlashTaskbar(AForm: TForm);

    // Enables or disables the application autostart registry entry
    class procedure RegAutoStart(const AEnable: boolean; const AppName, OldAppName: string);

    // Returns path relative to ARoot for display, or full path when outside root
    class function RelativeToRoot(const ARoot, APath: string): string;

    // Returns True when the file contains binary data or cannot be inspected
    class function IsBinaryFile(const AFileName: string): boolean;
  end;

implementation

const
  MAX_ALLOWED_UNCOMPRESSED = 2048 * 1024 * 1024;

  {%Region -fold TZipExtractHelper}

type
  // Extracts a single named entry from a zip archive into a memory stream.
  // Exists only because TUnZipper's event handlers are "of object" and
  // therefore cannot be plain nested procedures inside a class method
  TZipExtractHelper = class
  private
    FEntryName: string;
    FCaptured: TMemoryStream;
  public
    constructor Create(const AEntryName: string);
    destructor Destroy; override;
    procedure HandleCreateStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    procedure HandleDoneStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    property Captured: TMemoryStream read FCaptured;
  end;

constructor TZipExtractHelper.Create(const AEntryName: string);
begin
  inherited Create;
  FEntryName := AEntryName;
  FCaptured := nil;
end;

destructor TZipExtractHelper.Destroy;
begin
  // Captured ownership was transferred to the caller, nothing to free here
  inherited Destroy;
end;

procedure TZipExtractHelper.HandleCreateStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  // The unzipper expects the handler to provide the destination stream
  AStream := TMemoryStream.Create;
end;

procedure TZipExtractHelper.HandleDoneStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  // Only keep the requested entry; the caller owns the stream afterwards
  if SameText(AItem.ArchiveFileName, FEntryName) then
  begin
    AStream.Position := 0;
    FCaptured := TMemoryStream(AStream);
    AStream := nil; // prevent the unzipper from freeing our result
  end;
  // For other entries we leave AStream intact so the unzipper frees it
end;

{%EndRegion}

{%Region -fold TZipExtractListHelper}

type
  // Collects every matching entry from a zip archive into a caller-supplied
  // TStrings list; each item carries the extracted stream in Objects
  TZipExtractListHelper = class
  private
    FExtension: string;
    FList: TStrings;
  public
    constructor Create(const AExtension: string; AList: TStrings);
    procedure HandleCreateStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    procedure HandleDoneStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
  end;

constructor TZipExtractListHelper.Create(const AExtension: string; AList: TStrings);
begin
  inherited Create;
  FExtension := LowerCase(AExtension);
  FList := AList;
end;

procedure TZipExtractListHelper.HandleCreateStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  AStream := TMemoryStream.Create;
end;

procedure TZipExtractListHelper.HandleDoneStream(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  // Keep only entries with the requested extension; others are released
  // by the unzipper since AStream is left untouched
  if (FExtension = '') or SameText(ExtractFileExt(AItem.ArchiveFileName), FExtension) then
  begin
    AStream.Position := 0;
    FList.AddObject(ExtractFileName(AItem.ArchiveFileName), AStream);
    AStream := nil; // ownership transferred to the caller
  end;
end;

{%EndRegion}

class function TOS.SetCursorTo(Control: TControl; const ResName: string; CursorIndex: integer = 1001): boolean;
var
  ResStream: TResourceStream;
  Curs: TCursorImage;
begin
  Result := False;
  if not Assigned(Control) then Exit;

  ResStream := nil;
  Curs := TCursorImage.Create;
  try
    try
      ResStream := TResourceStream.Create(HInstance, ResName, RT_RCDATA);
      ResStream.Position := 0;
      Curs.LoadFromStream(ResStream);
      Screen.Cursors[CursorIndex] := Curs.ReleaseHandle;
      Control.Cursor := CursorIndex;
      Result := True;
    except
      Result := False;
    end;
  finally
    ResStream.Free;
    Curs.Free;
  end;
end;

class function TOS.SetFileTypeIcon(const Ext: string; IconIndex: integer): boolean;
var
  AppPath: string;
  {$IFDEF WINDOWS}
  Reg: TRegistry;
  IconPath: string;
  {$ENDIF}
  {$IFDEF Linux}
  //ThemeFile: TextFile;
  MimeFile: TextFile;
  DesktopFile: TextFile;
  MimeType: string;
  UserHome: string;
  {$ENDIF}
  {$IFDEF MacOS}
  PlistFile: TextFile;
  BundlePath: string;
  UserHome: string;
  {$ENDIF}

  {$IFDEF Linux}
  procedure SaveIconFromResources(const ResName, OutputPath: string; ResType: pchar = RT_RCDATA);
  var
    ResourceStream: TResourceStream;
    FileStream: TFileStream;
  begin
    try
      // Open the resource stream (ResName is the name of the resource, e.g., "icon.png")
      ResourceStream := TResourceStream.Create(HInstance, ResName, ResType);
      try
        // Create the output file
        FileStream := TFileStream.Create(OutputPath, fmCreate);
        try
          // Copy the content of the resource to the file
          FileStream.CopyFrom(ResourceStream, ResourceStream.Size);
        finally
          FileStream.Free; // Free the file stream
        end;
      finally
        ResourceStream.Free; // Free the resource stream
      end;
      Writeln('Icon successfully saved to: ', OutputPath); // Success message
    except
      on E: Exception do
        Writeln('Error while saving the icon: ', E.Message); // Error message
    end;
  end;
  {$ENDIF}
begin
  Result := False; // Initialize result to false

  {$IFDEF WINDOWS}
  try
    Reg := TRegistry.Create;
    AppPath := Application.ExeName;
    Reg.RootKey := HKEY_CLASSES_ROOT;

    // Create a key for the file extension
    if Reg.OpenKey(Ext, True) then
    begin
      Reg.WriteString('', 'trayslate'); // Assign the class name
      Reg.CloseKey;
    end;

    // Create a key for Trayslate
    if Reg.OpenKey('trayslate\DefaultIcon', True) then
    begin
      IconPath := Format('%s,%d', [AppPath, IconIndex]);
      Reg.WriteString('', IconPath); // Set the icon path
      Reg.CloseKey;
    end;

    // Create a key for opening the file
    if Reg.OpenKey('trayslate\shell\open\command', True) then
    begin
      Reg.WriteString('', Format('"%s" "%%1"', [AppPath])); // Command to open the file
      Reg.CloseKey;
    end;

    Result := True; // Set result to true if all operations succeeded
  except
    on E: Exception do
    begin
      ; // Handle any exceptions here (optional: log the error)
    end;
  end;

  Reg.Free; // Free the registry object
  {$ENDIF}

  {$IFDEF Linux}
  try
    AppPath := Application.ExeName;
    MimeType := 'application/x-trayslate';
    UserHome := GetEnvironmentVariable('HOME');

    // Create necessary directories if they do not exist
    ForceDirectories(UserHome + '/.local/share/mime/packages/');
    ForceDirectories(UserHome + '/.local/share/applications/');
    //ForceDirectories(UserHome + '/.local/share/icons/hicolor/48x48/mimetypes');

    //SaveIconFromResources('X-TASKDOC', UserHome + '/.local/share/icons/hicolor/48x48/mimetypes/x-taskdoc.png');

    // Create the index.theme file for the icon theme
    //AssignFile(ThemeFile, UserHome + '/.local/share/icons/hicolor/index.theme');
    //Rewrite(ThemeFile);
    //Writeln(ThemeFile, '[Icon Theme]');
    //Writeln(ThemeFile, 'Name=Hicolor');
    //Writeln(ThemeFile, 'Comment=Fallback icon theme');
    //Writeln(ThemeFile, 'Hidden=true');
    //Writeln(ThemeFile, 'Directories=48x48/mimetypes');
    //Writeln(ThemeFile, '');
    //Writeln(ThemeFile, '[48x48/mimetypes]');
    //Writeln(ThemeFile, 'Size=48'); // Specify available icon sizes
    //Writeln(ThemeFile, 'Type=Fixed'); // Type can be Fixed or Scalable
    //CloseFile(ThemeFile);

    // Create a .xml file for MIME type
    AssignFile(MimeFile, UserHome + '/.local/share/mime/packages/x-trayslate.xml');
    Rewrite(MimeFile);
    Writeln(MimeFile, '<?xml version="1.0" encoding="UTF-8"?>');
    Writeln(MimeFile, '<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">');
    Writeln(MimeFile, '  <mime-type type="', MimeType, '">');
    Writeln(MimeFile, '    <comment>Trayslate file</comment>');
    Writeln(MimeFile, '    <glob pattern="*', Ext, '"/>');
    //Writeln(MimeFile, '    <icon name="x-taskdoc"/>');
    Writeln(MimeFile, '  </mime-type>');
    Writeln(MimeFile, '</mime-info>');
    CloseFile(MimeFile);

    // Create a .desktop file
    AssignFile(DesktopFile, UserHome + '/.local/share/applications/x-trayslate.desktop');
    Rewrite(DesktopFile);
    Writeln(DesktopFile, '[Desktop Entry]');
    Writeln(DesktopFile, 'Name=Trayslate');
    Writeln(DesktopFile, 'Exec=', AppPath, ' %f');
    Writeln(DesktopFile, 'Type=Application');
    Writeln(DesktopFile, 'MimeType=', MimeType);
    CloseFile(DesktopFile);

    // Update MIME database
    if (FpSystem('xdg-mime install --mode user ' + UserHome + '/.local/share/mime/packages/x-trayslate.xml') = 0) and
      (FpSystem('xdg-icon-resource install --context mimetypes --size 48 ' + UserHome +
      '/.local/share/icons/hicolor/48x48/mimetypes/x-taskdoc.png x-taskdoc') = 0) and
      (FpSystem('update-mime-database ' + UserHome + '/.local/share/mime') = 0) and
      (FpSystem('gtk-update-icon-cache ' + UserHome + '/.local/share/icons/hicolor -f') = 0) and
      (FpSystem('xdg-desktop-menu install --mode user ' + UserHome + '/.local/share/applications/x-trayslate.desktop') = 0) then
    begin
      Result := True; // Indicate success
    end
    else
    begin
      // Log error or handle failure
      Writeln('Error updating MIME database or desktop menu.');
    end;
  except
    on E: Exception do
    begin
      Writeln('Error: ', E.Message); // Print the error message for diagnosis
      Exit;
    end;
  end;
  {$ENDIF}

  {$IFDEF MacOS}
  try
    AppPath := Application.ExeName;
    UserHome := GetEnvironmentVariable('HOME');
    BundlePath := UserHome + '/Library/Application Support/Trayslate'; // Define a bundle path for the app

    // Create directory for app support if it does not exist
    if not DirectoryExists(BundlePath) then
      CreateDir(BundlePath);

    // Create a .plist file for the application
    AssignFile(PlistFile, BundlePath + '/com.example.trayslate.plist'); // Adjust the bundle identifier as needed
    Rewrite(PlistFile);
    Writeln(PlistFile, '<?xml version="1.0" encoding="UTF-8"?>');
    Writeln(PlistFile, '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">');
    Writeln(PlistFile, '<plist version="1.0">');
    Writeln(PlistFile, '<dict>');
    Writeln(PlistFile, '  <key>CFBundleTypeDeclarations</key>');
    Writeln(PlistFile, '  <array>');
    Writeln(PlistFile, '    <dict>');
    Writeln(PlistFile, '      <key>CFBundleTypeName</key>');
    Writeln(PlistFile, '      <string>Trayslate file</string>');
    Writeln(PlistFile, '      <key>CFBundleTypeRole</key>');
    Writeln(PlistFile, '      <string>Editor</string>');
    Writeln(PlistFile, '      <key>LSItemContentTypes</key>');
    Writeln(PlistFile, '      <array>');
    Writeln(PlistFile, '        <string>public.data</string>'); // Adjust the content type as needed
    Writeln(PlistFile, '      </array>');
    Writeln(PlistFile, '      <key>LSHandlerRank</key>');
    Writeln(PlistFile, '      <string>Owner</string>');
    Writeln(PlistFile, '      <key>CFBundleTypeIconFile</key>');
    Writeln(PlistFile, '      <string>your_icon.icns</string>'); // Replace with your icon file
    Writeln(PlistFile, '    </dict>');
    Writeln(PlistFile, '  </array>');
    Writeln(PlistFile, '</dict>');
    Writeln(PlistFile, '</plist>');
    CloseFile(PlistFile);

    // Associate the file extension with the application
    FpSystem(Format('duti -s com.example.trayslate .%s public.data', [Ext])); // Adjust the bundle identifier as needed

    Result := True; // Set result to true if all operations succeeded
  except
    on E: Exception do
    begin
      // Handle file creation error
      Exit;
    end;
  end;
  {$ENDIF}
end;

class procedure TOS.SetFormSmallIcon(AForm: TForm; const AIcon: TIcon);
{$IFDEF WINDOWS}
var
  BigIcon: HICON;
{$ENDIF}
begin
  // Apply the new icon (or restore default if nil)
  if AIcon = nil then
    AForm.Icon.LoadFromResourceName(HInstance, 'MAINICON')
  else
    AForm.Icon.Assign(AIcon);

  {$IFDEF WINDOWS}
  // Retrieve the cached big icon handle (stored in Tag on first call)
  {$PUSH}
  {$R-}
  BigIcon := HICON(AForm.Tag);
  if BigIcon = 0 then
  begin
    BigIcon := SendMessage(AForm.Handle, WM_GETICON, ICON_BIG, 0);
    AForm.Tag := PtrInt(BigIcon);   // save as signed (bits preserved, no range check)
  end;
  // Restore the big icon (taskbar) because Assign overwrites both
  if BigIcon <> 0 then
    SendMessage(AForm.Handle, WM_SETICON, ICON_BIG, BigIcon);
  {$POP}
  {$ENDIF}
end;

class procedure TOS.BringToFrontNoFocus(AForm: TForm);
{$IFDEF WINDOWS}
var
  ForegroundWnd: HWND;
  ForegroundThreadID, OurThreadID: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  // Restore if minimized
  if IsIconic(AForm.Handle) then
    ShowWindow(AForm.Handle, SW_RESTORE);

  ForegroundWnd := GetForegroundWindow;
  if (ForegroundWnd <> 0) and (ForegroundWnd <> AForm.Handle) then
  begin
    ForegroundThreadID := GetWindowThreadProcessId(ForegroundWnd, nil);
    OurThreadID := GetCurrentThreadId;
    if ForegroundThreadID <> OurThreadID then
    begin
      // Temporarily attach our input queue to the foreground thread's queue
      AttachThreadInput(OurThreadID, ForegroundThreadID, True);
      try
        // Now we are allowed to place our window above the foreground window
        SetWindowPos(AForm.Handle, HWND_TOP, 0, 0, 0, 0,
          SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE or SWP_SHOWWINDOW);
      finally
        AttachThreadInput(OurThreadID, ForegroundThreadID, False);
      end;
      Exit; // all done
    end;
  end;
  // Fallback: foreground window is ours or doesn't exist, just raise normally
  SetWindowPos(AForm.Handle, HWND_TOP, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  {$ELSE}
  AForm.BringToFront;
  {$ENDIF}
end;

class function TOS.IsWindowsVersionAtLeast(AMajor, AMinor: integer): boolean;
  {$IFDEF WINDOWS}
var
  Major: integer = 0;
  Minor: integer = 0;
  {$ENDIF}
begin
  {$IFDEF WINDOWS}
  // Cache the version globals as signed integers, they always fit
  Major := integer(Win32MajorVersion);
  Minor := integer(Win32MinorVersion);
  Result := (Major > AMajor) or ((Major = AMajor) and (Minor >= AMinor));
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

class function TOS.IsWindows8OrLater: boolean;
begin
  Result := IsWindowsVersionAtLeast(6, 2);
end;

class function TOS.IsWindows7: boolean;
begin
  {$IFDEF WINDOWS}
  Result := (Win32MajorVersion = 6) and (Win32MinorVersion = 1);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

class function TOS.IsWindows11: boolean;
begin
  {$IFDEF WINDOWS}
  Result := (Win32MajorVersion >= 10) and (Win32BuildNumber >= 22000);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

class function TOS.GetTickCountXp: DWORD;
  {$IFDEF WINDOWS}
type
  TGetTickCount64 = function: QWORD; stdcall;
var
  h: THandle;
  p: TGetTickCount64;
  {$ENDIF}
begin
  {$IFDEF WINDOWS}
  h := GetModuleHandle('kernel32.dll');
  if h <> 0 then
    Pointer(p) := GetProcAddress(h, 'GetTickCount64')
  else
    Pointer(p) := nil;
  if Assigned(p) then
    Result := DWORD(p())
  else
    Result := GetTickCount;
  {$ELSE}
  // For Linux, macOS and other platforms, use the built-in function from LclIntf
  Result := LclIntf.GetTickCount64;
  {$ENDIF}
end;

class procedure TOS.SleepBusy(MS: integer);
{$IFDEF WINDOWS}
var
  StartTick: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  StartTick := GetTickCountXp;
  while (GetTickCountXp - StartTick) < DWORD(MS) do
    Application.ProcessMessages;
  {$ELSE}
  // non Windows fallback – simple sleep, no message processing
  Sleep(MS);
  {$ENDIF}
end;

class procedure TOS.SleepLoop(ALoop: integer = 0; ASleep: integer = 0; AProcessMessages: boolean = True);
var
  i: integer;
begin
  if ALoop > 0 then
    for i := 1 to ALoop do
    begin
      if AProcessMessages then
        Application.ProcessMessages;
      if ASleep > 0 then
        SleepBusy(ASleep);
    end;
end;

class function TOS.GetRandom(ALength: integer): int64;
var
  MinVal, MaxVal: int64;
begin
  if ALength > 18 then ALength := 18;
  if ALength < 1 then ALength := 1;

  MinVal := Trunc(Power(10, ALength - 1));
  MaxVal := Trunc(Power(10, ALength)) - 1;

  // Note: Randomize should be called once during app startup
  Result := MinVal + RandomRange(0, MaxVal - MinVal + 1);
end;

class procedure TOS.FindFilesByMasks(const Directory: string; const Masks: array of string; TempFiles: TStringList);
var
  SR: TSearchRec;
  Mask: string;
  FullPath: string;
begin
  for Mask in Masks do
  begin
    FullPath := IncludeTrailingPathDelimiter(Directory) + Mask;
    if FindFirst(FullPath, faAnyFile, SR) = 0 then
    begin
      try
        repeat
          TempFiles.Add(IncludeTrailingPathDelimiter(Directory) + SR.Name);
        until FindNext(SR) <> 0;
      finally
        {$IFDEF Windows}
        FindClose(SR.FindHandle);
    {$ELSE}
        FindClose(SR);
    {$ENDIF}
      end;
    end;
  end;
end;

class function TOS.BufferEndsWithLineBreak(const Buffer: TBytes): boolean;
begin
  Result := False;
  if Length(Buffer) = 0 then Exit;

  if (Buffer[High(Buffer)] = byte(#10)) or (Buffer[High(Buffer)] = byte(#13)) then
    Result := True;
end;

class function TOS.FileEndsWithLineBreak(const FileName: string): boolean;
var
  Bytes: TBytes;
begin
  Bytes := LoadFileAsBytes(FileName);
  Result := BufferEndsWithLineBreak(Bytes);
end;

class function TOS.LoadFileAsBytes(const FileName: string): TBytes;
var
  FS: TFileStream;
begin
  Result := nil;
  SetLength(Result, 0);
  if not FileExists(FileName) then Exit;

  FS := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[0], FS.Size);
  finally
    FS.Free;
  end;
end;

class function TOS.GetConsoleEncoding: string;
var
  Output: TStringList;
  Process: TProcess;
  Encoding: string;
begin
  Result := 'utf-8'; // Default to UTF-8
  Process := TProcess.Create(nil);
  Output := TStringList.Create;
  try
    {$IFDEF Windows}
    Process.Executable := 'cmd.exe';
    Process.Parameters.Add('/C chcp'); // Execute the chcp command
    {$ELSE}
    Process.Executable := '/bin/bash';
    Process.Parameters.Add('-c');
    Process.Parameters.Add('locale charmap'); // Check the character encoding
    {$ENDIF}

    Process.Options := [poUsePipes, poNoConsole];
    Process.Execute;

    Output.LoadFromStream(Process.Output);

    // Check the output of chcp or locale charmap command
    if Output.Count > 0 then
    begin
      {$IFDEF Windows}
      if Pos('866', Output[0]) > 0 then
        Encoding := 'CP866'           // Russian (Cyrillic)
      else if Pos('850', Output[0]) > 0 then
        Encoding := 'CP850'           // Western European
      else if Pos('437', Output[0]) > 0 then
        Encoding := 'CP437'           // United States
      else if Pos('1252', Output[0]) > 0 then
        Encoding := 'CP1252'          // Western European (Windows)
      else if Pos('65001', Output[0]) > 0 then
        Encoding := 'utf-8'           // UTF-8
      else if Pos('936', Output[0]) > 0 then
        Encoding := 'GB2312'          // Simplified Chinese
      else if Pos('950', Output[0]) > 0 then
        Encoding := 'Big5'            // Traditional Chinese
      else if Pos('932', Output[0]) > 0 then
        Encoding := 'Shift-JIS'       // Japanese
      else if Pos('949', Output[0]) > 0 then
        Encoding := 'CP949'           // Korean
      else if Pos('1251', Output[0]) > 0 then
        Encoding := 'CP1251';         // Cyrillic (Windows)
    {$ELSE}
      // For Linux and macOS, check the output of `locale charmap`
      Encoding := Trim(Output[0]);
    {$ENDIF}
    end;

    if Encoding <> '' then
      Result := Encoding;
  finally
    Output.Free;
    Process.Free;
  end;
end;

class function TOS.IsPortable(const SettingsFile: string = 'form_settings.json'): boolean;
  {$IFDEF WINDOWS}
var
  exeDir: string;
  baseDir: string;
  {$ENDIF}
begin
  {$IFDEF WINDOWS}
  // Get directory where exe is located
  exeDir := ExtractFilePath(ParamStr(0));

  // Default mode: use LOCALAPPDATA or APPDATA
  baseDir := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if baseDir = '' then
    baseDir := SysUtils.GetEnvironmentVariable('APPDATA');

  // Portable mode: settings file or portable marker exists near exe and not in default data directory
  Result := (FileExists(ConcatPaths([exeDir, SettingsFile])) or FileExists(ConcatPaths([exeDir, 'portable']))) and
    (ExcludeTrailingPathDelimiter(exeDir) <> ExcludeTrailingPathDelimiter(baseDir));
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

class function TOS.GetSettingsDirectory(const AppName: string; const FileName: string = '';
  const SettingsFile: string = 'form_settings.json'): string;
  {$IFDEF WINDOWS}
var
  baseDir: string;
  {$ENDIF}
begin
  if IsPortable(SettingsFile) then
    Result := ConcatPaths([ExtractFilePath(ParamStr(0)), FileName])
  else
  begin
    {$IFDEF WINDOWS}
    // Default mode: use LOCALAPPDATA or APPDATA
    baseDir := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
    if baseDir = '' then
      baseDir := SysUtils.GetEnvironmentVariable('APPDATA');
    Result := ConcatPaths([baseDir, AppName, FileName]);
    {$ELSE}
    // Unix-like systems: use ~/.config/<AppName>
    Result := ConcatPaths([IncludeTrailingPathDelimiter(GetUserDir), '.config', AppName, FileName]);
    {$ENDIF}
  end;
end;

class procedure TOS.Log(const AppName, Msg: string; const LogFileName: string = 'exception.log');
var
  logDir: string;
  logFile: string;
  f: TextFile;
begin
  // Get the directory for application data
  logDir := GetSettingsDirectory(AppName);

  // Ensure the directory exists
  if not ForceDirectories(logDir) then
    Exit; // Cannot create directory, silent fail

  logFile := IncludeTrailingPathDelimiter(logDir) + LogFileName;

  AssignFile(f, logFile);
  try
    if FileExists(logFile) then
      Append(f)
    else
      Rewrite(f);
    WriteLn(f, FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' ' + Msg);
  finally
    CloseFile(f);
  end;
end;

class function TOS.GetExceptionStackTrace(E: Exception): string;
var
  I: integer;
begin
  Result := 'Exception address: ' + BackTraceStrFunc(ExceptAddr) + LineEnding;

  if E <> nil then
  begin
    Result := Result + 'Exception class: ' + E.ClassName + LineEnding + 'Message: ' + E.Message + LineEnding;
  end;

  if ExceptFrameCount > 0 then
  begin
    Result := Result + 'Stack trace:' + LineEnding;
    for I := 0 to ExceptFrameCount - 1 do
      Result := Result + '  ' + BackTraceStrFunc(ExceptFrames[I]) + LineEnding;
  end;
end;

class function TOS.CompressMemoryStream(InputStream: TMemoryStream; ALevel: integer = Z_DEFAULT_COMPRESSION): TMemoryStream;
var
  Source, Dest: pchar;
  SourceLen, DestLen: cardinal;
  MemPtr: pchar;
begin
  if InputStream.Size = 0 then
  begin
    Result := TMemoryStream.Create;
    Exit;
  end;

  InputStream.Position := 0;
  SourceLen := InputStream.Size;
  Source := InputStream.Memory;

  Result := TMemoryStream.Create;
  try
    // Calculate maximum possible compressed size
    DestLen := SourceLen + ((SourceLen + 7) shr 3) + ((SourceLen + 63) shr 6) + 11;

    // Allocate buffer: 4 bytes for original size + compressed data
    Result.SetSize(4 + DestLen);

    MemPtr := Result.Memory;

    // Skip the first 4 bytes reserved for OriginalSize
    Dest := MemPtr;
    Inc(pbyte(Dest), 4);

    // Compress with the specified level; DestLen is updated to actual size
    if compress2(Dest, DestLen, Source, SourceLen, ALevel) <> Z_OK then
      raise Exception.Create('Compression failed');

    // Store original (uncompressed) size in the first 4 bytes
    PCardinal(MemPtr)^ := SourceLen;

    // Shrink buffer to the real compressed size
    Result.SetSize(4 + DestLen);
    Result.Position := 0;
  except
    Result.Free;
    raise;
  end;
end;

class function TOS.DecompressMemoryStream(InputStream: TMemoryStream): TMemoryStream;
var
  Source, Dest: pchar;
  OriginalSize, DestLen: cardinal;
  MemPtr: pchar;
begin
  if InputStream.Size = 0 then
  begin
    Result := TMemoryStream.Create;
    Exit;
  end;

  InputStream.Position := 0;
  MemPtr := InputStream.Memory;

  // read original uncompressed size
  OriginalSize := PCardinal(MemPtr)^;

  if (InputStream.Size < 4 + 1) or (OriginalSize = 0) or (OriginalSize > MAX_ALLOWED_UNCOMPRESSED) then
    raise Exception.Create('Operation failed');

  Source := MemPtr;
  Inc(pbyte(Source), 4); // compressed data starts after 4 bytes

  Result := TMemoryStream.Create;
  try
    DestLen := OriginalSize;
    Result.SetSize(DestLen);
    Dest := Result.Memory;

    if uncompress(Dest, DestLen, Source, InputStream.Size - 4) <> Z_OK then
      raise Exception.Create('Operation failed');

    Result.Position := 0;
  except
    Result.Free;
    raise;
  end;
end;

class function TOS.ZipStreamToFile(const AInputStream: TStream; const AArchiveFileName, AEntryName: string): boolean;
var
  Zipper: TZipper;
begin
  Result := False;
  if (AInputStream = nil) or (AArchiveFileName = '') or (AEntryName = '') then
    Exit;
  AInputStream.Position := 0;
  Zipper := TZipper.Create;
  try
    try
      Zipper.FileName := AArchiveFileName;
      Zipper.Entries.AddFileEntry(AInputStream, AEntryName);
      Zipper.ZipAllFiles;
      Result := True;
    except
      // The caller decides how to react to a write failure
      Result := False;
    end;
  finally
    Zipper.Free;
  end;
end;

class function TOS.UnZipFileToStream(const AArchiveFileName, AEntryName: string; out AOutputStream: TMemoryStream): boolean;
var
  UnZipper: TUnZipper;
  Helper: TZipExtractHelper;
  FileList: TStringList;
begin
  Result := False;
  AOutputStream := nil;
  if not FileExists(AArchiveFileName) then
    Exit;

  Helper := TZipExtractHelper.Create(AEntryName);
  try
    FileList := TStringList.Create;
    try
      FileList.Add(AEntryName);
      UnZipper := TUnZipper.Create;
      try
        try
          UnZipper.FileName := AArchiveFileName;
          UnZipper.OnCreateStream := @Helper.HandleCreateStream;
          UnZipper.OnDoneStream := @Helper.HandleDoneStream;
          UnZipper.UnZipFiles(FileList);
        except
          ; // A corrupt or unreadable archive leaves Result = False
        end;
      finally
        UnZipper.Free;
      end;
    finally
      FileList.Free;
    end;

    if Helper.Captured <> nil then
    begin
      AOutputStream := Helper.Captured;
      Result := True;
    end;
  finally
    Helper.Free;
  end;
end;

class function TOS.UnZipFileToList(const AArchiveFileName, AExtensionFilter: string; AList: TStrings): boolean;
var
  UnZipper: TUnZipper;
  Helper: TZipExtractListHelper;
  I: integer;
begin
  Result := False;
  if (AList = nil) or not FileExists(AArchiveFileName) then
    Exit;

  AList.Clear;
  Helper := TZipExtractListHelper.Create(AExtensionFilter, AList);
  try
    UnZipper := TUnZipper.Create;
    try
      try
        UnZipper.FileName := AArchiveFileName;
        UnZipper.OnCreateStream := @Helper.HandleCreateStream;
        UnZipper.OnDoneStream := @Helper.HandleDoneStream;
        UnZipper.UnZipAllFiles;
        Result := True;
      except
        // Release any streams already collected before the failure
        for I := 0 to AList.Count - 1 do
          TMemoryStream(AList.Objects[I]).Free;
        AList.Clear;
        Result := False;
      end;
    finally
      UnZipper.Free;
    end;
  finally
    Helper.Free;
  end;
end;

class function TOS.ZipListToFile(AList: TStrings; const AArchiveFileName: string): boolean;
var
  Zipper: TZipper;
  I: integer;
  Stream: TMemoryStream;
begin
  Result := False;
  if (AList = nil) or (AArchiveFileName = '') or (AList.Count = 0) then
    Exit;

  Zipper := TZipper.Create;
  try
    try
      Zipper.FileName := AArchiveFileName;
      for I := 0 to AList.Count - 1 do
      begin
        Stream := TMemoryStream(AList.Objects[I]);
        if Assigned(Stream) then
        begin
          Stream.Position := 0;
          Zipper.Entries.AddFileEntry(Stream, AList[I]);
        end;
      end;
      Zipper.ZipAllFiles;
      Result := True;
    except
      Result := False;
    end;
  finally
    Zipper.Free;
  end;
end;

class procedure TOS.ForceForegroundWindow(hWnd: THandle);
{$IFDEF WINDOWS}
var
  ForegroundThreadID: DWORD;
  ThisThreadID: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  if GetForegroundWindow = hWnd then Exit;
  ForegroundThreadID := GetWindowThreadProcessId(GetForegroundWindow, nil);
  ThisThreadID := GetWindowThreadProcessId(hWnd, nil);
  if ForegroundThreadID <> ThisThreadID then
  begin
    AttachThreadInput(ThisThreadID, ForegroundThreadID, True);
    SetForegroundWindow(hWnd);
    AttachThreadInput(ThisThreadID, ForegroundThreadID, False);
  end
  else
    SetForegroundWindow(hWnd);
  {$ENDIF}
end;

class procedure TOS.ForceRestartApp;
var
  {$IFDEF MSWINDOWS}
  ExePath: string;
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
  {$ELSE}
  ExePath: string;
  AProcess: TProcess;
  {$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  ExePath := '';
  StartupInfo := Default(TStartupInfo);
  ProcessInfo := Default(TProcessInformation);

  // Get the path to the current executable file
  SetLength(ExePath, MAX_PATH);
  SetLength(ExePath, GetModuleFileName(0, PChar(ExePath), MAX_PATH));

  // Launch a new instance of the application
  FillChar(StartupInfo, SizeOf(StartupInfo), 0);
  StartupInfo.cb := SizeOf(StartupInfo);
  if CreateProcess(PChar(ExePath), nil, nil, nil, False, 0, nil, nil, StartupInfo, ProcessInfo) then
  begin
    // Close handles to avoid resource leaks
    CloseHandle(ProcessInfo.hThread);
    CloseHandle(ProcessInfo.hProcess);
  end;

  // Forcefully terminate the current process
  TerminateProcess(GetCurrentProcess, 1);
  {$ELSE}
  // Linux implementation
  ExePath := ExpandFileName(ParamStr(0));

  // Launch a new instance of the application
  AProcess := TProcess.Create(nil);
  try
    AProcess.Executable := ExePath;
    AProcess.Options := [poDetached];
    AProcess.Execute;
  finally
    AProcess.Free;
  end;

  // Forcefully terminate the current process
  Halt(1);
  {$ENDIF}
end;

class procedure TOS.ShowFileInExplorer(const AFileName: string);
var
  Process: TProcess = nil;
  FullPath: string = '';
begin
  FullPath := ExpandFileName(AFileName);
  // Exit silently if file does not exist
  if not FileExists(FullPath) then
    Exit;

  Process := TProcess.Create(nil);
  try
    {$IFDEF WINDOWS}
    // Windows: explorer.exe with /select parameter highlights the file
    Process.Executable := 'explorer.exe';
    Process.Parameters.Add('/select,' + FullPath.QuotedString('"'));
    {$ENDIF}
    {$IFDEF DARWIN}
    // macOS: open with -R flag reveals the file in Finder
    Process.Executable := 'open';
    Process.Parameters.Add('-R');
    Process.Parameters.Add(FullPath);
    {$ENDIF}
    {$IFDEF UNIX}
    {$IFNDEF DARWIN}
    // Linux: try known file managers that support selecting a file
    if FileExists('/usr/bin/nautilus') then
    begin
      Process.Executable := 'nautilus';
      Process.Parameters.Add('--select');
      Process.Parameters.Add(FullPath);
    end
    else if FileExists('/usr/bin/dolphin') then
    begin
      Process.Executable := 'dolphin';
      Process.Parameters.Add('--select');
      Process.Parameters.Add(FullPath);
    end
    else if FileExists('/usr/bin/thunar') then
    begin
      Process.Executable := 'thunar';
      Process.Parameters.Add('--select');
      Process.Parameters.Add(FullPath);
    end
    else if FileExists('/usr/bin/nemo') then
    begin
      Process.Executable := 'nemo';
      Process.Parameters.Add(FullPath);
    end
    else if FileExists('/usr/bin/caja') then
    begin
      Process.Executable := 'caja';
      Process.Parameters.Add('--select');
      Process.Parameters.Add(FullPath);
    end
    else if FileExists('/usr/bin/krusader') then
    begin
      // krusader has no select option, open its parent folder
      Process.Executable := 'krusader';
      Process.Parameters.Add(ExtractFilePath(FullPath));
    end
    else
    begin
      // Fallback: xdg-open opens the folder without selecting the file
      Process.Executable := 'xdg-open';
      Process.Parameters.Add(ExtractFilePath(FullPath));
    end;
    {$ENDIF}
    {$ENDIF}

    Process.Execute;
  finally
    Process.Free;
  end;
end;

class function TOS.OpenFile(const AFileName: string): boolean;
var
  FullPath: string = '';
begin
  Result := False;
  if AFileName = '' then
    Exit;

  FullPath := ExpandFileName(AFileName);

  // Nothing to open when the target is missing
  if not FileExists(FullPath) and not DirectoryExists(FullPath) then
    Exit;

  // OpenDocument uses ShellExecute on Windows, open on macOS and xdg-open on Linux
  Result := OpenDocument(FullPath);
end;

{$IFDEF WINDOWS}
function FindExecutableW(lpFile: pwidechar; lpDirectory: pwidechar; lpResult: pwidechar): PtrInt; stdcall;
  external 'shell32.dll' name 'FindExecutableW';
{$ENDIF}

{$IFDEF DARWIN}
type
  TCFStringRef = Pointer;
  TCFURLRef = Pointer;
  TCFAllocatorRef = Pointer;
  TCFIndex = PtrInt;
  TCFStringEncoding = cardinal;
  TLSRolesMask = cardinal;

function CFStringCreateWithCString(Allocator: TCFAllocatorRef; CString: pansichar; Encoding: TCFStringEncoding): TCFStringRef;
  cdecl; external '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation' name 'CFStringCreateWithCString';

function CFURLCopyFileSystemPath(URL: TCFURLRef; PathStyle: cardinal): TCFStringRef; cdecl;
  external '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation' name 'CFURLCopyFileSystemPath';

function CFStringGetCString(TheString: TCFStringRef; Buffer: pansichar; BufferSize: TCFIndex; Encoding: TCFStringEncoding): boolean;
  cdecl; external '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation' name 'CFStringGetCString';

procedure CFRelease(Obj: Pointer); cdecl; external '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation' name 'CFRelease';

function LSCopyDefaultApplicationURLForContentType(ContentType: TCFStringRef; Roles: TLSRolesMask; ApplicationURL: PPointer): integer;
  cdecl; external '/System/Library/Frameworks/CoreServices.framework/CoreServices' name 'LSCopyDefaultApplicationURLForContentType';
{$ENDIF}

class function TOS.OpenFileAsText(const AFileName: string): boolean;
var
  FullPath: string;
  TempFile: string;
  AppPath: string;
  TempHandle: TLCLHandle;
  Proc: TProcess;
  {$IFDEF LINUX}
  DesktopID: string;
  DataDirs: TStringList;
  SearchDir: string;
  DataHome: string;
  I: integer;
  {$ENDIF}
  Counter: integer;
  {$IFDEF WINDOWS}
  TempFileW: unicodestring;
  AppPathW: unicodestring;
  AppBuffer: array[0..MAX_PATH - 1] of widechar;
  {$ENDIF}
{$IFDEF DARWIN}
  ContentType: TCFStringRef;
  AppURL: TCFURLRef;
  AppPathRef: TCFStringRef;
  AppBuffer: array[0..32767] of ansichar;
{$ENDIF}

  function CreateTempTextFile: boolean;
  begin
    Result := False;
    Counter := 0;

    repeat
      Inc(Counter);

      TempFile := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'pobatch-' + IntToStr(GetTickCount64) +
        '-' + IntToStr(Counter) + '.txt';

      TempHandle := FileCreate(TempFile);
      if TempHandle <> TLCLHandle(-1) then
      begin
        FileClose(TempHandle);
        Result := True;
        Exit;
      end;
    until Counter >= 100;
  end;

  function ExecuteCapture(const AExecutable: string; const AParameters: array of string; out AOutput: string): boolean;
  var
    AProcess: TProcess;
    AOutputList: TStringList;
    J: integer;
  begin
    Result := False;
    AOutput := string.Empty;

    AProcess := TProcess.Create(nil);
    AOutputList := TStringList.Create;
    try
      AProcess.Executable := AExecutable;

      for J := Low(AParameters) to High(AParameters) do
        AProcess.Parameters.Add(AParameters[J]);

      AProcess.Options := [poUsePipes, poWaitOnExit];
      AProcess.Execute;

      AOutputList.LoadFromStream(AProcess.Output);
      AOutput := AOutputList.Text;

      Result := AProcess.ExitStatus = 0;
    finally
      AOutputList.Free;
      AProcess.Free;
    end;
  end;

  {$IFDEF LINUX}
  function FindDesktopEntry(const ARootDir: string; const ADesktopID: string): string;
  var
    SearchResult: TSearchRec;
    CurrentPath: string;
    RelativePath: string;
  begin
    Result := string.Empty;

    if FindFirst(IncludeTrailingPathDelimiter(ARootDir) + '*', faAnyFile, SearchResult) <> 0 then
      Exit;

    try
      repeat
        if (SearchResult.Name = '.') or (SearchResult.Name = '..') then
          Continue;

        CurrentPath := IncludeTrailingPathDelimiter(ARootDir) + SearchResult.Name;

        if (SearchResult.Attr and faDirectory) <> 0 then
        begin
          Result := FindDesktopEntry(CurrentPath, ADesktopID);
          if Result <> string.Empty then
            Exit;
        end
        else if SameText(ExtractFileExt(SearchResult.Name), '.desktop') then
        begin
          RelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(SearchDir), CurrentPath);

          RelativePath := StringReplace(RelativePath, PathDelim, '-', [rfReplaceAll]);

          if SameText(RelativePath, ADesktopID) then
          begin
            Result := CurrentPath;
            Exit;
          end;
        end;
      until FindNext(SearchResult) <> 0;
    finally
      FindClose(SearchResult);
    end;
  end;

  function GetFileURI(const AFileName: string): string;
  const
    HexChars = '0123456789ABCDEF';
  var
    UTF8Name: utf8string;
    C: byte;
    J: integer;
  begin
    Result := 'file://';
    UTF8Name := utf8string(AFileName);

    for J := 1 to Length(UTF8Name) do
    begin
      C := byte(UTF8Name[J]);

      if ((C >= Ord('a')) and (C <= Ord('z'))) or ((C >= Ord('A')) and (C <= Ord('Z'))) or
        ((C >= Ord('0')) and (C <= Ord('9'))) or (C = Ord('/')) or (C = Ord('-')) or (C = Ord('_')) or
        (C = Ord('.')) or (C = Ord('~')) then
        Result := Result + ansichar(C)
      else
        Result := Result + '%' + HexChars[(C shr 4) + 1] + HexChars[(C and $0F) + 1];
    end;
  end;
  {$ENDIF}
begin
  Result := False;
  FullPath := ExpandFileName(AFileName);
  TempFile := string.Empty;
  AppPath := string.Empty;

  // Validate the original file
  if (AFileName = string.Empty) or not FileExists(FullPath) then
    Exit;

  if not CreateTempTextFile then
    Exit;

  try
    {$IFDEF WINDOWS}
    // Resolve the application associated with .txt files
    TempFileW := UTF8Decode(TempFile);

    if FindExecutableW(pwidechar(TempFileW), nil, @AppBuffer[0]) <= 32 then
      Exit;

    AppPathW := pwidechar(@AppBuffer[0]);
    AppPath := UTF8Encode(AppPathW);

    // Open the original file with the resolved application
    Proc := TProcess.Create(nil);
    try
      Proc.Executable := AppPath;
      Proc.Parameters.Add(FullPath);
      Proc.Execute;
      Result := True;
    finally
      Proc.Free;
    end;

    {$ELSE}
      {$IFDEF LINUX}
    // Get the default application for plain text
    if not ExecuteCapture('xdg-mime', ['query', 'default', 'text/plain'], DesktopID) then
      Exit;

    DesktopID := Trim(DesktopID);
    if DesktopID = string.Empty then
      Exit;

    // Search user and system application directories
    DataDirs := TStringList.Create;
    try
      DataHome := SysUtils.GetEnvironmentVariable('XDG_DATA_HOME');

      if DataHome = string.Empty then
      DataHome := IncludeTrailingPathDelimiter(
        SysUtils.GetEnvironmentVariable('HOME')
      ) + '.local/share';

      DataDirs.Add(
        IncludeTrailingPathDelimiter(DataHome) + 'applications'
      );

      SearchDir := SysUtils.GetEnvironmentVariable('XDG_DATA_DIRS');
      if SearchDir = string.Empty then
        SearchDir := '/usr/local/share:/usr/share';

      ExtractStrings([':'], [], PChar(SearchDir), DataDirs);

      AppPath := string.Empty;

      for I := 0 to DataDirs.Count - 1 do
      begin
        SearchDir := IncludeTrailingPathDelimiter(DataDirs[I]);

        if ExtractFileName(ExcludeTrailingPathDelimiter(SearchDir)) <>
          'applications' then
          SearchDir := SearchDir + 'applications' + PathDelim;

        if not DirectoryExists(SearchDir) then
          Continue;

        AppPath := FindDesktopEntry(SearchDir, DesktopID);

        if AppPath <> string.Empty then
          Break;
      end;
    finally
      DataDirs.Free;
    end;

    if AppPath = string.Empty then
      Exit;

    // Launch the selected desktop application with the original file
    Proc := TProcess.Create(nil);
    try
      Proc.Executable := 'gio';
      Proc.Parameters.Add('launch');
      Proc.Parameters.Add(AppPath);
      Proc.Parameters.Add(GetFileURI(FullPath));
      Proc.Execute;
      Result := True;
    finally
      Proc.Free;
    end;

      {$ELSE}
        {$IFDEF DARWIN}
    // Resolve the default application for plain text through LaunchServices
    ContentType := nil;
    AppURL := nil;
    AppPathRef := nil;

    ContentType := CFStringCreateWithCString(
      nil,
      PAnsiChar(UTF8String('public.plain-text')),
      $08000100
    );

    if ContentType = nil then
      Exit;

    try
      if LSCopyDefaultApplicationURLForContentType(
        ContentType,
        $FFFFFFFF,
        @AppURL
      ) <> 0 then
        Exit;

      if AppURL = nil then
        Exit;

      try
        AppPathRef := CFURLCopyFileSystemPath(AppURL, 0);
        if AppPathRef = nil then
          Exit;

        try
          if not CFStringGetCString(
            AppPathRef,
            @AppBuffer[0],
            SizeOf(AppBuffer),
            $08000100
          ) then
            Exit;

          AppPath := UTF8String(PAnsiChar(@AppBuffer[0]));
        finally
          CFRelease(AppPathRef);
        end;
      finally
        CFRelease(AppURL);
      end;
    finally
      CFRelease(ContentType);
    end;

    if AppPath = string.Empty then
      Exit;

    // Open the original file with the resolved application
    Proc := TProcess.Create(nil);
    try
      Proc.Executable := '/usr/bin/open';
      Proc.Parameters.Add('-a');
      Proc.Parameters.Add(AppPath);
      Proc.Parameters.Add(FullPath);
      Proc.Execute;
      Result := True;
    finally
      Proc.Free;
    end;
        {$ENDIF}
      {$ENDIF}
    {$ENDIF}
  finally
    // Remove the temporary association file
    if TempFile <> string.Empty then
      SysUtils.DeleteFile(TempFile);
  end;
end;

class function TOS.GetTimestamp: int64;
  {$IFDEF MSWINDOWS}
var
  SystemTime: TFileTime = (dwLowDateTime: 0; dwHighDateTime: 0);
  Bias: int64;
  {$ELSE}
var
  TimeVal: TTimeVal;
  {$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  // Get current system time in UTC (100-nanosecond intervals since January 1, 1601)
  GetSystemTimeAsFileTime(SystemTime);

  // Combine into a single 64-bit integer
  Result := int64(SystemTime.dwHighDateTime) shl 32 or SystemTime.dwLowDateTime;

  // Difference in 100-nanosecond intervals between 1601 and 1970
  Bias := 116444736000000000;

  // Convert to Unix Timestamp in milliseconds
  Result := (Result - Bias) div 10000;
  {$ELSE}
  // Get current time in seconds and microseconds since Unix epoch
  fpGetTimeOfDay(@TimeVal, nil);

  // Convert to Unix Timestamp in milliseconds
  Result := int64(TimeVal.tv_sec) * 1000 + TimeVal.tv_usec div 1000;
  {$ENDIF}
end;

class function TOS.GetTimestampMod(const SourceText: string): string;
var
  i, TotalI, id: integer;
  CurrentMillis, Timestamp: int64;
begin
  // 1. Counting char
  TotalI := 0;
  for i := 1 to Length(SourceText) do
    if SourceText[i] = 'i' then
      Inc(TotalI);

  // 2. Take the current Unix time in milliseconds (UTC)
  //    assumes TOS.GetTimestamp returns Int64
  CurrentMillis := TOS.GetTimestamp;

  // 3. If there are no 'i' characters, return the timestamp unchanged
  if TotalI = 0 then
    Timestamp := CurrentMillis
  else
  begin
    // 4. Calculate the divisor
    id := TotalI + 1;

    // 5. Round up to the next multiple of id
    //    (matches the original JavaScript implementation)
    Timestamp := CurrentMillis - (CurrentMillis mod id) + id;
  end;

  // 6. Return as a string (ready to insert into JSON)
  Result := IntToStr(Timestamp);
end;

class procedure TOS.FlashTaskbar(AForm: TForm);
{$IFDEF WINDOWS}
var
  FlashInfo: TFlashWInfo;
{$ENDIF}
begin
  if not Assigned(AForm) then
    Exit;
  {$IFDEF WINDOWS}
  // Skip when the application already has focus or is shutting down
  if Application.Terminated or Application.Active then
    Exit;
  FlashInfo.cbSize := SizeOf(FlashInfo);
  FlashInfo.hwnd := AForm.Handle;
  // Flash the taskbar button until the window comes to foreground
  FlashInfo.dwFlags := FLASHW_TRAY or FLASHW_TIMERNOFG;
  FlashInfo.uCount := 0;
  FlashInfo.dwTimeout := 0;
  FlashWindowEx(@FlashInfo);
  {$ENDIF}
end;

class procedure TOS.RegAutoStart(const AEnable: boolean; const AppName, OldAppName: string);
{$IFDEF WINDOWS}
var
  Reg: TRegistry;
  ExeName: string;
{$ELSE}
var
  ConfigPath, AutoStartPath, FileName, ExeName: string;
  Lines: TStringList;

  function GetFileName(const AName: string): string;
  begin
    Result := StringReplace(AName, ' ', '-', [rfReplaceAll]) + '.desktop';
  end;

  procedure DeleteEntry(const AName: string);
  var
    EntryPath: string;
  begin
    if AName = string.Empty then
      Exit;

    EntryPath := IncludeTrailingPathDelimiter(AutoStartPath) + GetFileName(AName);

    if FileExists(EntryPath) then
      DeleteFile(EntryPath);
  end;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  ExeName := '"' + ParamStr(0) + '"';

  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;

    if Reg.OpenKey('Software\Microsoft\Windows\CurrentVersion\Run', True) then
    begin
      // Remove old entry only if name changed
      if (AppName <> OldAppName) and Reg.ValueExists(OldAppName) then
        Reg.DeleteValue(OldAppName);

      if AEnable then
        Reg.WriteString(AppName, ExeName)
      else
      begin
        if Reg.ValueExists(AppName) then
          Reg.DeleteValue(AppName);

        // Also clean legacy key when disabling
        if Reg.ValueExists(OldAppName) then
          Reg.DeleteValue(OldAppName);
      end;
    end;
  finally
    Reg.Free;
  end;
  {$ELSE}
  ConfigPath := GetEnvironmentVariable('XDG_CONFIG_HOME');

  if ConfigPath = string.Empty then
    ConfigPath := IncludeTrailingPathDelimiter(GetUserDir) + '.config';

  AutoStartPath := IncludeTrailingPathDelimiter(ConfigPath) + 'autostart';
  FileName := IncludeTrailingPathDelimiter(AutoStartPath) + GetFileName(AppName);

  // Remove old entry only if name changed
  if (AppName <> OldAppName) then
    DeleteEntry(OldAppName);

  if AEnable then
  begin
    if not ForceDirectories(AutoStartPath) then
      Exit;

    ExeName := StringReplace(ParamStr(0), '\', '\\', [rfReplaceAll]);
    ExeName := StringReplace(ExeName, '"', '\"', [rfReplaceAll]);

    Lines := TStringList.Create;
    try
      Lines.Add('[Desktop Entry]');
      Lines.Add('Type=Application');
      Lines.Add('Name=' + AppName);
      Lines.Add('Exec="' + ExeName + '"');
      Lines.Add('Terminal=false');
      Lines.Add('X-GNOME-Autostart-enabled=true');
      Lines.SaveToFile(FileName);
    finally
      Lines.Free;
    end;
  end
  else
  begin
    DeleteEntry(AppName);
    DeleteEntry(OldAppName);
  end;
  {$ENDIF}
end;

class function TOS.RelativeToRoot(const ARoot, APath: string): string;
begin
  if Pos(LowerCase(IncludeTrailingPathDelimiter(ARoot)), LowerCase(APath)) = 1 then
    Result := Copy(APath, Length(ARoot) + 1, MaxInt)
  else
    Result := APath;
end;

class function TOS.IsBinaryFile(const AFileName: string): boolean;
var
  Stream: TFileStream;
  Buffer: array of byte = nil;
  ReadCount, I: integer;
begin
  Result := False;
  try
    Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Buffer, 4096);
      ReadCount := Stream.Read(Buffer[0], Length(Buffer));
      for I := 0 to ReadCount - 1 do
        if Buffer[I] = 0 then
          Exit(True);
    finally
      Stream.Free;
    end;
  except
    Result := True;
  end;
end;

end.
