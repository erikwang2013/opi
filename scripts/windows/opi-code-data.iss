// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT
//
// opi.iss 的 [Code] 片段：Windows 安装目录用户数据按用户隔离。
// {app}\data 只给 SYSTEM / Administrators / CREATOR OWNER 完整控制；Users 仅有
// 此目录的读与创建子目录权限（RX,AD），不能读/改/删其他用户创建的 u-<hash> 子目录。
// 旧版 v1.31.24 的根级 JSON 保留 Users 只读权限，供升级后首次迁移读取。

procedure HardenUserDataDir();
var
  DataDir: String;
  ResultCode: Integer;
begin
  DataDir := ExpandConstant('{app}\data');
  if not DirExists(DataDir) then
  begin
    Log('opi: data dir missing, skip ACL hardening');
    Exit;
  end;
  if Exec(ExpandConstant('{sys}\icacls.exe'),
    '"' + DataDir + '" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-3-0:(OI)(CI)F" "*S-1-5-32-545:(RX,AD)"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
    Log('opi: hardened data dir (icacls=0)')
  else
    Log('opi: failed to harden data dir (icacls=' + IntToStr(ResultCode) + ')');
  if FileExists(DataDir + '\opi_user_words.json') or FileExists(DataDir + '\custom_phrases.json') or FileExists(DataDir + '\custom_phrases_en.json') then
  begin
    if Exec(ExpandConstant('{sys}\icacls.exe'),
      '"' + DataDir + '\*.json" /grant "*S-1-5-32-545:R"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
      Log('opi: kept legacy data readable (icacls=' + IntToStr(ResultCode) + ')')
    else
      Log('opi: failed to run legacy data icacls');
  end;
end;
