// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT
//
// opi.iss 的 [Code] 片段：Windows 安装目录用户数据按用户隔离。
// {app}\data 只给 SYSTEM / Administrators / CREATOR OWNER 完整控制；Users 仅有
// 此目录的读与创建子目录权限（RX,AD），不能读/改/删其他用户创建的 u-<hash> 子目录。
// 旧版 v1.31.24 的根级 JSON 保留 Users 只读权限，供升级后首次迁移读取。

function HardenUserDataDir(): Boolean;
var
  DataDir: String;
  ResultCode: Integer;
begin
  Result := False;
  DataDir := ExpandConstant('{app}\data');
  if not DirExists(DataDir) then
  begin
    Log('opi: data dir missing, skip ACL hardening');
    Exit;
  end;
  if Exec(ExpandConstant('{sys}\icacls.exe'),
    '"' + DataDir + '" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-3-0:(OI)(CI)F" "*S-1-5-32-545:(RX,AD)"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
  begin
    Log('opi: hardened data dir (icacls=0)');
    Result := True;
  end
  else
    Log('opi: failed to harden data dir (icacls=' + IntToStr(ResultCode) + ')');
  if FileExists(DataDir + '\opi_user_words.json') or FileExists(DataDir + '\custom_phrases.json') or FileExists(DataDir + '\custom_phrases_en.json') then
  begin
    if Exec(ExpandConstant('{sys}\icacls.exe'),
      '"' + DataDir + '\*.json" /grant "*S-1-5-32-545:R"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
      Log('opi: kept legacy data readable (icacls=0)')
    else
    begin
      Log('opi: failed to grant legacy data read (icacls=' + IntToStr(ResultCode) + ')');
      Result := False;
    end;
  end;
end;

function AnySubDir(const Dir: String): Boolean;
var
  FindRec: TFindRec;
begin
  Result := False;
  if not FindFirst(Dir + '\*', FindRec) then
    Exit;
  try
    repeat
      if (FindRec.Name <> '.') and (FindRec.Name <> '..') and
         DirExists(Dir + '\' + FindRec.Name) then
      begin
        Result := True;
        Exit;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

procedure DeleteCurrentUserInstallData();
var
  Base, Path, Marker, Owner, Profile, UserName: String;
  FindRec: TFindRec;
  Lines: TArrayOfString;
begin
  Base := ExpandConstant('{app}\data');
  if not DirExists(Base) then
    Exit;
  Profile := Lowercase(RemoveBackslash(ExpandConstant('{userprofile}')));
  UserName := Lowercase(ExpandConstant('{username}'));
  if FindFirst(Base + '\*', FindRec) then
  try
    repeat
      if (FindRec.Name <> '.') and (FindRec.Name <> '..') and
         DirExists(Base + '\' + FindRec.Name) then
      begin
        Path := Base + '\' + FindRec.Name;
        Marker := Path + '\.owner';
        Owner := '';
        if FileExists(Marker) and LoadStringsFromFile(Marker, Lines) and (GetArrayLength(Lines) > 0) then
          Owner := Lowercase(Trim(Lines[0]));
        if (Owner <> '') and ((Owner = Profile) or (Owner = UserName)) then
        begin
          if DelTree(Path, True, True, True) then
            Log('opi: removed current user data ' + Path)
          else
            Log('opi: could not remove current user data ' + Path);
        end;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
  if not AnySubDir(Base) then
  begin
    if FindFirst(Base + '\*.json', FindRec) then
    try
      repeat
        if not DeleteFile(Base + '\' + FindRec.Name) then
          Log('opi: could not remove legacy user data ' + FindRec.Name);
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  if not RemoveDir(Base) then
    Log('opi: kept data dir (other users or locked files remain): ' + Base);
end;

procedure RemoveInstallUserData(AllUsers: Boolean);
begin
  if AllUsers then
    DelTree(ExpandConstant('{app}\data'), True, True, True)
  else
    DeleteCurrentUserInstallData();
end;
