# vim $PROFIlE 명령으로 현재 환경에 맞는 설정 파일을 수정할 수 있다

function ClaudeWithAllowingDangerouslySkipPermissions {
    claude --allow-dangerously-skip-permissions
}
Set-Alias -Name clauder -Value ClaudeWithAllowingDangerouslySkipPermissions

# Ctrl+D 로 쉘 닫기
Set-PSReadLineKeyHandler -Key Ctrl+d -Function DeleteCharOrExit
