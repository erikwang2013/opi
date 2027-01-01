// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT
//
// opi.iss 的 [Code] 片段：Windows 安装目录用户数据按用户隔离。
// {app}\data 只给 SYSTEM / Administrators / CREATOR OWNER 完整控制；Users 仅有
// 此目录的读与创建子目录权限（RX,AD），不能读/改/删其他用户创建的 u-<hash> 子目录。
// 旧版 v1.31.24 的根级 JSON 由安装器迁移到当前用户 u-<hash> 后删除，不再保留全局可读。

function UserDataDirName(const Identity: String): String;
begin
  Result := 'u-' + Copy(Lowercase(GetSHA256OfUnicodeString(Identity)), 1, 16);
end;

function MigrateLegacyUserData(const DataDir: String): Boolean;
var
  Profile, Target, GrantUser: String;
  FindRec: TFindRec;
  ResultCode: Integer;
  Src, Dst: String;
begin
  Result := True;
  if not FindFirst(DataDir + '\*.json', FindRec) then
    Exit;
  try
    Profile := GetEnv('USERPROFILE');
    if Profile = '' then
      Profile := ExpandConstant('{userprofile}');
    if Profile = '' then
      Profile := GetEnv('USERNAME');
    Target := DataDir + '\' + UserDataDirName(Profile);
    if not ForceDirectories(Target) then
    begin
      Log('opi: failed to create user data dir ' + Target);
      Result := False;
      Exit;
    end;
    GrantUser := GetUserNameString;
    if GrantUser = '' then
      GrantUser := ExpandConstant('{username}');
    if Exec(ExpandConstant('{sys}\icacls.exe'),
      '"' + Target + '" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "' + GrantUser + ':(OI)(CI)F"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
      Log('opi: prepared migrated user data dir (icacls=0)')
    else
    begin
      Log('opi: failed to grant migrated user data dir (icacls=' + IntToStr(ResultCode) + ')');
      Result := False;
      Exit;
    end;
    repeat
      if not DirExists(DataDir + '\' + FindRec.Name) then
      begin
        Src := DataDir + '\' + FindRec.Name;
        Dst := Target + '\' + FindRec.Name;
        if (not FileExists(Dst)) and (not CopyFile(Src, Dst, False)) then
        begin
          Log('opi: failed to migrate legacy user data ' + FindRec.Name);
          Result := False;
          Exit;
        end;
        if FileExists(Dst) then
        begin
          if not DeleteFile(Src) then
          begin
            Log('opi: migrated but could not remove legacy file ' + FindRec.Name);
            Result := False;
            Exit;
          end;
        end;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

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
  if not (Exec(ExpandConstant('{sys}\icacls.exe'),
    '"' + DataDir + '" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-3-0:(OI)(CI)F" "*S-1-5-32-545:(RX,AD)"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0)) then
  begin
    Log('opi: failed to harden data dir (icacls=' + IntToStr(ResultCode) + ')');
    Exit;
  end;
  Log('opi: hardened data dir (icacls=0)');
  if not MigrateLegacyUserData(DataDir) then
    Exit;
  Result := True;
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
  Base, EnvProfile, ConstProfile, Path: String;
  FindRec: TFindRec;
  Keys: array[0..2] of String;
  I: Integer;
begin
  Base := ExpandConstant('{app}\data');
  if not DirExists(Base) then
    Exit;
  EnvProfile := GetEnv('USERPROFILE');
  ConstProfile := ExpandConstant('{userprofile}');
  Keys[0] := '';
  Keys[1] := '';
  Keys[2] := '';
  if EnvProfile <> '' then
    Keys[0] := UserDataDirName(EnvProfile)
  else
    Keys[0] := UserDataDirName(GetEnv('USERNAME'));
  if (ConstProfile <> '') and (ConstProfile <> EnvProfile) then
    Keys[1] := UserDataDirName(ConstProfile);
  Keys[2] := UserDataDirName(GetEnv('USERNAME'));
  for I := 0 to 2 do
  begin
    Path := Keys[I];
    if (Path <> '') and DirExists(Base + '\' + Path) then
    begin
      if DelTree(Base + '\' + Path, True, True, True) then
        Log('opi: removed current user data ' + Path)
      else
        Log('opi: could not remove current user data ' + Path);
    end;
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
