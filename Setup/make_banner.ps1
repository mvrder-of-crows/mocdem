# Run this ONCE to generate banner.txt
# After running, banner.txt will display the stylized MoC-DEM logo correctly forever.

$b = [char]0x2588  # full block
$tl = [char]0x2554; $tr = [char]0x2557
$bl = [char]0x255A; $br = [char]0x255D
$h  = [char]0x2550; $v  = [char]0x2551
$ul = [char]0x255A; $ur = [char]0x255D
$dl = [char]0x2554; $dr = [char]0x2557

$lines = @(
    "  $b$b$b" + [char]0x2557 + "   $b$b$b" + [char]0x2557 + " $b$b$b$b$b$b" + [char]0x2557 + "  $b$b$b$b$b$b" + [char]0x2557 + "       $b$b$b$b$b$b" + [char]0x2557 + " $b$b$b$b$b$b$b" + [char]0x2557 + "$b$b$b" + [char]0x2557 + "   $b$b$b" + [char]0x2557,
    "  $b$b$b$b" + [char]0x2557 + " $b$b$b$b" + [char]0x2551 + "$b$b" + [char]0x2554 + [char]0x2550 + [char]0x2550 + [char]0x2550 + "$b$b" + [char]0x2557 + "$b$b" + [char]0x2554 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + " " + [char]0x2500 + [char]0x2500 + [char]0x2500 + [char]0x2500 + " $b$b" + [char]0x2554 + [char]0x2550 + [char]0x2550 + "$b$b" + [char]0x2557 + "$b$b" + [char]0x2554 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + "$b$b$b$b" + [char]0x2557 + " $b$b$b$b" + [char]0x2551,
    "  $b$b" + [char]0x2554 + "$b$b$b$b" + [char]0x2554 + "$b$b" + [char]0x2551 + "$b$b" + [char]0x2551   + "   $b$b" + [char]0x2551 + "$b$b" + [char]0x2551 + "           $b$b" + [char]0x2551 + "  $b$b" + [char]0x2551 + "$b$b$b$b$b" + [char]0x2557 + "  $b$b" + [char]0x2554 + "$b$b$b$b" + [char]0x2554 + "$b$b" + [char]0x2551,
    "  $b$b" + [char]0x2551 + [char]0x255A + "$b$b" + [char]0x2554 + [char]0x255D + "$b$b" + [char]0x2551 + "$b$b" + [char]0x2551   + "   $b$b" + [char]0x2551 + "$b$b" + [char]0x2551 + "           $b$b" + [char]0x2551 + "  $b$b" + [char]0x2551 + "$b$b" + [char]0x2554 + [char]0x2550 + [char]0x2550 + [char]0x255D + "  $b$b" + [char]0x2551 + [char]0x255A + "$b$b" + [char]0x2554 + [char]0x255D + "$b$b" + [char]0x2551,
    "  $b$b" + [char]0x2551 + " " + [char]0x255A + [char]0x2550 + [char]0x255D + " $b$b" + [char]0x2551 + [char]0x255A + "$b$b$b$b$b$b" + [char]0x2554 + [char]0x255D + [char]0x255A + "$b$b$b$b$b$b" + [char]0x2557 + "      $b$b$b$b$b$b" + [char]0x2554 + [char]0x255D + "$b$b$b$b$b$b$b" + [char]0x2551 + "$b$b" + [char]0x2551 + " " + [char]0x255A + [char]0x2550 + [char]0x255D + " $b$b" + [char]0x2551,
    "  " + [char]0x255A + [char]0x2550 + [char]0x255D + "     " + [char]0x255A + [char]0x2550 + [char]0x255D + " " + [char]0x255A + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + "  " + [char]0x255A + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + "      " + [char]0x255A + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + " " + [char]0x255A + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x2550 + [char]0x255D + [char]0x255A + [char]0x2550 + [char]0x255D + "     " + [char]0x255A + [char]0x2550 + [char]0x255D
)

[System.IO.File]::WriteAllLines("C:\MoC-DEM\banner.txt", $lines, [System.Text.Encoding]::UTF8)
Write-Host "banner.txt written successfully." -ForegroundColor Green
