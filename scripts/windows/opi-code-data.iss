// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT
//
// opi.iss 的 [Code] 片段：Windows 程序数据目录 ACL。
// 用户数据（自定义短语 / 学习词频 / 设置）统一写在 `%LOCALAPPDATA%\opi`（Windows
// 自带的按用户隔离目录）；`{app}\data` 只保留只读的旧版迁移文件可选回退。
// 因此这里只给 SYSTEM / Administrators 完全控制、Users 只读（**不再给 AD**：
// 允许任意本地用户建子目录会让其抢先创建别人的可预测 u-<hash> 目录）。

function UserDataDirName(const Identity: String): String;
begin
  Result := 'u-' + Copy(Lowercase(GetSHA256OfUnicodeString(Identity)), 1, 16);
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
    '"' + DataDir + '" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-32-545:(RX)"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0)) then
  begin
    Log('opi: failed to harden data dir (icacls=' + IntToStr(ResultCode) + ')');
    Exit;
  end;
  Log('opi: hardened data dir (icacls=0)');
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
