<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    applySecurityHeaders(true);
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

requireAuthenticatedRole($pdo, ['HRD', 'Admin'], true);

$startDate   = trim((string) ($_GET['start_date'] ?? date('Y-m-01')));
$endDate     = trim((string) ($_GET['end_date'] ?? date('Y-m-d')));
$today       = date('Y-m-d');
$currentHour = (int) date('H');

if (!isStrictValidDate($startDate)) {
    $startDate = date('Y-m-01');
}
if (!isStrictValidDate($endDate)) {
    $endDate = $today;
}
if ($startDate > $endDate) {
    [$startDate, $endDate] = [$endDate, $startDate];
}
if ($endDate > $today) {
    $endDate = $today;
}

$dtStartCheck = new DateTime($startDate);
$dtEndCheck   = new DateTime($endDate);
if ($dtStartCheck->diff($dtEndCheck)->days > 366) {
    jsonResponse(false, 'Rentang tanggal ekspor maksimal 366 hari.', null, 400);
}

function sanitizeSpreadsheetText(string $text): string
{
    $trimmed = ltrim($text);
    if ($trimmed !== '' && in_array($trimmed[0], ['=', '+', '-', '@', "\t", "\r"], true)) {
        return "'" . $text;
    }
    return $text;
}

function xmlEsc(string $text): string
{
    $safe = sanitizeSpreadsheetText($text);
    return htmlspecialchars($safe, ENT_XML1 | ENT_COMPAT, 'UTF-8');
}

function colLetter(int $colIndex): string
{
    $letter = '';
    while ($colIndex > 0) {
        $rem = ($colIndex - 1) % 26;
        $letter = chr(65 + $rem) . $letter;
        $colIndex = intdiv($colIndex - 1, 26);
    }
    return $letter;
}

function formatTanggalIndoUpper(string $dateStr): string
{
    $hariMap = [
        1 => 'SENIN', 2 => 'SELASA', 3 => 'RABU',
        4 => 'KAMIS', 5 => 'JUMAT', 6 => 'SABTU', 7 => 'MINGGU',
    ];
    $bulanMap = [
        1 => 'JANUARI', 2 => 'FEBRUARI', 3 => 'MARET', 4 => 'APRIL',
        5 => 'MEI', 6 => 'JUNI', 7 => 'JULI', 8 => 'AGUSTUS',
        9 => 'SEPTEMBER', 10 => 'OKTOBER', 11 => 'NOVEMBER', 12 => 'DESEMBER',
    ];
    $dt   = new DateTime($dateStr);
    $hari = $hariMap[(int) $dt->format('N')];
    $tgl  = $dt->format('d');
    $bln  = $bulanMap[(int) $dt->format('n')];
    $thn  = $dt->format('Y');
    return "{$hari}, {$tgl} {$bln} {$thn}";
}

function formatPeriodeIndoUpper(string $dateStr): string
{
    $bulanMap = [
        1 => 'JANUARI', 2 => 'FEBRUARI', 3 => 'MARET', 4 => 'APRIL',
        5 => 'MEI', 6 => 'JUNI', 7 => 'JULI', 8 => 'AGUSTUS',
        9 => 'SEPTEMBER', 10 => 'OKTOBER', 11 => 'NOVEMBER', 12 => 'DESEMBER',
    ];
    $dt  = new DateTime($dateStr);
    $tgl = $dt->format('d');
    $bln = $bulanMap[(int) $dt->format('n')];
    $thn = $dt->format('Y');
    return "{$tgl} {$bln} {$thn}";
}

function detectDocExt(?string $base64): string
{
    if ($base64 === null) {
        return '';
    }
    $clean = trim($base64);
    if ($clean === '') {
        return '';
    }
    $head = strtolower(substr($clean, 0, 80));
    if (str_contains($head, 'application/pdf')) {
        return 'PDF';
    }
    if (str_starts_with($clean, 'JVBERi0')) {
        return 'PDF';
    }
    if (str_contains($head, 'image/png')) {
        return 'PNG';
    }
    if (str_starts_with($clean, 'iVBORw0KGgo')) {
        return 'PNG';
    }
    if (str_contains($head, 'image/jpeg')) {
        return 'JPG';
    }
    if (str_contains($head, 'image/jpg')) {
        return 'JPG';
    }
    if (str_starts_with($clean, '/9j/')) {
        return 'JPG';
    }
    return 'Dokumen';
}

function buildRowXml(int $rowIdx, array $cells, float $height = 22.0): string
{
    $xml = '<row r="' . $rowIdx . '" ht="' . $height . '" customHeight="1">';
    foreach ($cells as $colIdx => $cell) {
        $ref   = colLetter($colIdx) . $rowIdx;
        $style = $cell['s'] ?? 0;
        $val   = $cell['v'] ?? '';
        $type  = $cell['t'] ?? 's';

        if ($val === null) {
            $xml .= '<c r="' . $ref . '" s="' . $style . '"/>';
        } elseif ($val === '') {
            $xml .= '<c r="' . $ref . '" s="' . $style . '"/>';
        } elseif ($type === 'n') {
            $xml .= '<c r="' . $ref . '" s="' . $style . '"><v>' . $val . '</v></c>';
        } else {
            $xml .= '<c r="' . $ref . '" s="' . $style . '" t="inlineStr"><is><t xml:space="preserve">' . xmlEsc((string) $val) . '</t></is></c>';
        }
    }
    $xml .= '</row>';
    return $xml;
}

function buildXlsxBinary(array $files): string
{
    $dataBuffer = '';
    $centralDir = '';
    $offset     = 0;
    $count      = 0;

    foreach ($files as $name => $content) {
        $uSize = strlen($content);
        $crc   = crc32($content);

        if (function_exists('gzdeflate')) {
            $method     = 8;
            $compressed = gzdeflate($content, 6);
            if ($compressed === false) {
                throw new RuntimeException('Gagal mengompresi data XML.');
            }
        } else {
            $method     = 0;
            $compressed = $content;
        }

        $cSize   = strlen($compressed);
        $nameLen = strlen($name);

        $localHeader = "\x50\x4b\x03\x04"
            . pack('vvvvvVVVvv', 20, 0, $method, 0, 0, $crc, $cSize, $uSize, $nameLen, 0)
            . $name;

        $centralHeader = "\x50\x4b\x01\x02"
            . pack('vvvvvvVVVvvvvvVV', 20, 20, 0, $method, 0, 0, $crc, $cSize, $uSize, $nameLen, 0, 0, 0, 0, 0, $offset)
            . $name;

        $dataBuffer .= $localHeader . $compressed;
        $centralDir .= $centralHeader;
        $offset     += strlen($localHeader) + $cSize;
        $count++;
    }

    $cdSize   = strlen($centralDir);
    $cdOffset = $offset;
    $eocd     = "\x50\x4b\x05\x06"
        . pack('vvvvVVv', 0, 0, $count, $count, $cdSize, $cdOffset, 0);

    return $dataBuffer . $centralDir . $eocd;
}

try {
    $stmtUsers = $pdo->query("SELECT id, nama_lengkap, email FROM users WHERE role = 'Intern' ORDER BY nama_lengkap ASC");
    $interns = $stmtUsers->fetchAll();

    $attMap  = [];
    $taskMap = [];
    if ($startDate <= $endDate) {
        $stmtAtt = $pdo->prepare("
            SELECT user_id, attendance_date, clock_in_time, clock_out_time,
                   status, is_outside_office, justification, selfie_base64, document_base64
            FROM attendances
            WHERE attendance_date BETWEEN :start_date AND :end_date
        ");
        $stmtAtt->execute([':start_date' => $startDate, ':end_date' => $endDate]);
        foreach ($stmtAtt->fetchAll() as $row) {
            $attMap[$row['attendance_date']][(int) $row['user_id']] = $row;
        }

        $stmtTask = $pdo->prepare("
            SELECT user_id, task_date, title, attachment_name
            FROM daily_tasks
            WHERE task_date BETWEEN :start_date AND :end_date
        ");
        $stmtTask->execute([':start_date' => $startDate, ':end_date' => $endDate]);
        foreach ($stmtTask->fetchAll() as $row) {
            $taskMap[$row['task_date']][(int) $row['user_id']] = $row;
        }
    }

    $workDays = [];
    if ($startDate <= $endDate) {
        $cur = new DateTime($startDate);
        $end = new DateTime($endDate);
        while ($cur <= $end) {
            $dow = (int) $cur->format('N');
            if ($dow <= 5) {
                $workDays[] = $cur->format('Y-m-d');
            }
            $cur->modify('+1 day');
        }
    }

    $rekapPerIntern = [];
    foreach ($interns as $intern) {
        $uid = (int) $intern['id'];
        $rekapPerIntern[$uid] = [
            'nama'        => $intern['nama_lengkap'],
            'email'       => $intern['email'],
            'hadir'       => 0,
            'tepat_waktu' => 0,
            'terlambat'   => 0,
            'izin'        => 0,
            'sakit'       => 0,
            'alfa'        => 0,
            'task'        => 0,
            'daily_codes' => [],
        ];
    }

    // SHEET 1: Laporan Detail Harian
    $sheet1Rows   = [];
    $sheet1Merges = [];
    $r = 1;

    $periodeHeader = formatPeriodeIndoUpper($startDate) . ' - ' . formatPeriodeIndoUpper($endDate);
    $bannerCells = [1 => ['v' => "LAPORAN ABSENSI & TASK HARIAN INTERN SISMEDIKA  •  PERIODE FILTER: {$periodeHeader}", 's' => 1]];
    for ($c = 2; $c <= 8; $c++) {
        $bannerCells[$c] = ['v' => '', 's' => 1];
    }
    $sheet1Rows[]   = buildRowXml($r, $bannerCells, 28.0);
    $sheet1Merges[] = "A{$r}:H{$r}";
    $r += 2;

    foreach ($workDays as $dStr) {
        $dayTitle = 'HARI / TANGGAL : ' . formatTanggalIndoUpper($dStr);
        $dayCells = [1 => ['v' => $dayTitle, 's' => 2]];
        for ($c = 2; $c <= 8; $c++) {
            $dayCells[$c] = ['v' => '', 's' => 2];
        }
        $sheet1Rows[]   = buildRowXml($r, $dayCells, 23.0);
        $sheet1Merges[] = "A{$r}:H{$r}";
        $r++;

        $sheet1Rows[] = buildRowXml($r, [
            1 => ['v' => 'No', 's' => 3],
            2 => ['v' => 'Nama Lengkap', 's' => 4],
            3 => ['v' => 'Status', 's' => 3],
            4 => ['v' => 'Jam Masuk', 's' => 3],
            5 => ['v' => 'Jam Pulang', 's' => 3],
            6 => ['v' => 'Keterlambatan', 's' => 3],
            7 => ['v' => 'Lokasi & Keterangan', 's' => 4],
            8 => ['v' => "Task Hari Ini &\nLampiran", 's' => 4],
        ], 28.0);
        $r++;

        $no = 1;
        foreach ($interns as $intern) {
            $uid  = (int) $intern['id'];
            $att  = $attMap[$dStr][$uid] ?? null;
            $task = $taskMap[$dStr][$uid] ?? null;

            $statusText   = 'Alfa';
            $statusStyle  = 11;
            $jamMasuk     = '-';
            $jamPulang    = '-';
            $lateText     = '-';
            $lateStyle    = 12;
            $lokasiText   = 'Tidak ada absensi';
            $lokasiStyle  = 16;
            $matrixCode   = 'A';

            if ($att !== null) {
                $rawStatus = $att['status'];
                $jamMasuk  = !empty($att['clock_in_time']) ? substr($att['clock_in_time'], 0, 5) : '-';
                $jamPulang = !empty($att['clock_out_time']) ? substr($att['clock_out_time'], 0, 5) : '-';

                $isOutside = ((int) ($att['is_outside_office'] ?? 0)) === 1;
                $justif    = trim((string) ($att['justification'] ?? ''));
                $hasSelfie = !empty($att['selfie_base64']);
                $docExt    = detectDocExt($att['document_base64'] ?? null);

                if (in_array($rawStatus, ['Tepat Waktu', 'Terlambat'], true)) {
                    $statusText  = 'Hadir';
                    $statusStyle = 8;
                    $rekapPerIntern[$uid]['hadir']++;

                    if ($rawStatus === 'Tepat Waktu') {
                        $lateText  = 'Tepat Waktu';
                        $lateStyle = 8;
                        $rekapPerIntern[$uid]['tepat_waktu']++;
                        $matrixCode = 'H';
                    } else {
                        $rekapPerIntern[$uid]['terlambat']++;
                        $matrixCode = 'T';
                        $lateMinutes = 0;
                        if (!empty($att['clock_in_time'])) {
                            $inSec     = strtotime($dStr . ' ' . $att['clock_in_time']);
                            $cutoffSec = strtotime($dStr . ' 08:00:00');
                            if ($inSec > $cutoffSec) {
                                $lateMinutes = (int) floor(($inSec - $cutoffSec) / 60);
                            }
                        }
                        $lateText  = $lateMinutes > 0 ? "Terlambat {$lateMinutes} menit" : 'Terlambat';
                        $lateStyle = 9;
                    }

                    if ($isOutside) {
                        $extraParts = [];
                        if ($justif !== '') {
                            $extraParts[] = "Alasan: {$justif}";
                        }
                        if ($hasSelfie) {
                            $extraParts[] = 'Foto';
                        }
                        if ($docExt !== '') {
                            $extraParts[] = $docExt;
                        }
                        $lokasiText = count($extraParts) > 0
                            ? 'Luar Kantor (' . implode(' + ', $extraParts) . ')'
                            : 'Luar Kantor';
                    } else {
                        $lokasiText = $justif !== ''
                            ? "Dalam Kantor ({$justif})"
                            : 'Dalam Kantor';
                    }
                    $lokasiStyle = 6;
                } elseif ($rawStatus === 'Izin') {
                    $statusText  = 'Izin';
                    $statusStyle = 9;
                    $rekapPerIntern[$uid]['izin']++;
                    $matrixCode  = 'I';

                    $izinParts = [];
                    if ($justif !== '') {
                        $izinParts[] = $justif;
                    }
                    if ($docExt !== '') {
                        $izinParts[] = "Bukti Surat {$docExt}";
                    }
                    $lokasiText  = count($izinParts) > 0
                        ? 'Izin (' . implode(' - ', $izinParts) . ')'
                        : 'Izin';
                    $lokasiStyle = 14;
                } elseif ($rawStatus === 'Sakit') {
                    $statusText  = 'Sakit';
                    $statusStyle = 10;
                    $rekapPerIntern[$uid]['sakit']++;
                    $matrixCode  = 'S';

                    $sakitParts = [];
                    if ($justif !== '') {
                        $sakitParts[] = $justif;
                    }
                    if ($docExt !== '') {
                        $sakitParts[] = "Bukti Surat Dokter {$docExt}";
                    }
                    $lokasiText  = count($sakitParts) > 0
                        ? 'Sakit (' . implode(' - ', $sakitParts) . ')'
                        : 'Sakit';
                    $lokasiStyle = 15;
                } else {
                    $rekapPerIntern[$uid]['alfa']++;
                }
            } else {
                if ($dStr === $today && $currentHour < 17) {
                    $statusText  = 'Belum Absen';
                    $statusStyle = 12;
                    $lokasiText  = 'Belum melakukan absensi';
                    $lokasiStyle = 13;
                    $matrixCode  = '-';
                } else {
                    $rekapPerIntern[$uid]['alfa']++;
                }
            }

            $hasClockIn   = ($att !== null && !empty($att['clock_in_time']) && $att['clock_in_time'] !== '00:00:00');
            $hasClockOut  = ($att !== null && !empty($att['clock_out_time']) && $att['clock_out_time'] !== '00:00:00');
            $hasDailyTask = ($task !== null);

            if ($hasClockIn && $hasClockOut && $hasDailyTask) {
                $rekapPerIntern[$uid]['task']++;
                $taskText  = 'Terlapor';
                $taskStyle = 6;
            } else {
                $taskText  = 'Tidak Terlapor';
                $taskStyle = 13;
            }

            $rekapPerIntern[$uid]['daily_codes'][$dStr] = $matrixCode;

            $sheet1Rows[] = buildRowXml($r, [
                1 => ['v' => $no++, 's' => 5, 't' => 'n'],
                2 => ['v' => $intern['nama_lengkap'], 's' => 6],
                3 => ['v' => $statusText, 's' => $statusStyle],
                4 => ['v' => $jamMasuk, 's' => 5],
                5 => ['v' => $jamPulang, 's' => 5],
                6 => ['v' => $lateText, 's' => $lateStyle],
                7 => ['v' => $lokasiText, 's' => $lokasiStyle],
                8 => ['v' => $taskText, 's' => $taskStyle],
            ], 21.0);
            $r++;
        }

        $r++;
    }

    $sumHdrCells = [2 => ['v' => 'Total Kehadiran (Periode Filter) :', 's' => 4]];
    for ($c = 3; $c <= 6; $c++) {
        $sumHdrCells[$c] = ['v' => '', 's' => 4];
    }
    $sheet1Rows[]   = buildRowXml($r, $sumHdrCells, 23.0);
    $sheet1Merges[] = "B{$r}:F{$r}";
    $r++;

    foreach ($rekapPerIntern as $rep) {
        $sheet1Rows[] = buildRowXml($r, [
            2 => ['v' => $rep['nama'], 's' => 7],
            3 => ['v' => $rep['hadir'] . ' Hadir', 's' => 8],
            4 => ['v' => $rep['izin'] . ' Izin', 's' => $rep['izin'] > 0 ? 9 : 12],
            5 => ['v' => $rep['sakit'] . ' Sakit', 's' => $rep['sakit'] > 0 ? 10 : 12],
            6 => ['v' => $rep['alfa'] . ' Alfa', 's' => $rep['alfa'] > 0 ? 11 : 12],
        ], 21.0);
        $r++;
    }

    $merge1Xml = '';
    if (count($sheet1Merges) > 0) {
        $merge1Xml = '<mergeCells count="' . count($sheet1Merges) . '">';
        foreach ($sheet1Merges as $mRef) {
            $merge1Xml .= '<mergeCell ref="' . $mRef . '"/>';
        }
        $merge1Xml .= '</mergeCells>';
    }

    $sheet1Xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        . '<sheetViews><sheetView showGridLines="1" tabSelected="1" workbookViewId="0"/></sheetViews>'
        . '<sheetFormatPr defaultRowHeight="20"/>'
        . '<cols>'
        . '<col min="1" max="1" width="6" customWidth="1"/>'
        . '<col min="2" max="2" width="32" customWidth="1"/>'
        . '<col min="3" max="3" width="14" customWidth="1"/>'
        . '<col min="4" max="4" width="13" customWidth="1"/>'
        . '<col min="5" max="5" width="13" customWidth="1"/>'
        . '<col min="6" max="6" width="21" customWidth="1"/>'
        . '<col min="7" max="7" width="38" customWidth="1"/>'
        . '<col min="8" max="8" width="20" customWidth="1"/>'
        . '</cols>'
        . '<sheetData>' . implode('', $sheet1Rows) . '</sheetData>'
        . $merge1Xml
        . '</worksheet>';

    // SHEET 2: Rekap Matriks Bulanan
    $sheet2Rows = [];
    $totalCols2 = 2 + count($workDays) + 7;
    $lastCol2   = colLetter($totalCols2);

    $s2Banner = [1 => ['v' => "REKAP MATRIKS KEHADIRAN INTERN SISMEDIKA  •  PERIODE: {$periodeHeader}", 's' => 1]];
    for ($c = 2; $c <= $totalCols2; $c++) {
        $s2Banner[$c] = ['v' => '', 's' => 1];
    }
    $sheet2Rows[] = buildRowXml(1, $s2Banner, 28.0);

    $hdr2 = [
        1 => ['v' => 'No', 's' => 3],
        2 => ['v' => 'Nama Lengkap', 's' => 4],
    ];
    $colPtr = 3;
    foreach ($workDays as $dStr) {
        $hdr2[$colPtr++] = ['v' => date('d/m', strtotime($dStr)), 's' => 3];
    }
    $hdr2[$colPtr++] = ['v' => 'Hadir', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Tepat', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Telat', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Izin', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Sakit', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Alfa', 's' => 3];
    $hdr2[$colPtr++] = ['v' => 'Task', 's' => 3];
    $sheet2Rows[]    = buildRowXml(3, $hdr2, 25.0);

    $r2  = 4;
    $no2 = 1;
    foreach ($rekapPerIntern as $rep) {
        $row2 = [
            1 => ['v' => $no2++, 's' => 5, 't' => 'n'],
            2 => ['v' => $rep['nama'], 's' => 6],
        ];
        $cPtr = 3;
        foreach ($workDays as $dStr) {
            $code = $rep['daily_codes'][$dStr] ?? '-';
            $st   = match ($code) {
                'H'      => 8,
                'T', 'I' => 9,
                'S'      => 10,
                'A'      => 11,
                default  => 12,
            };
            $row2[$cPtr++] = ['v' => $code, 's' => $st];
        }
        $row2[$cPtr++] = ['v' => $rep['hadir'], 's' => 8, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['tepat_waktu'], 's' => 5, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['terlambat'], 's' => 9, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['izin'], 's' => 9, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['sakit'], 's' => 10, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['alfa'], 's' => 11, 't' => 'n'];
        $row2[$cPtr++] = ['v' => $rep['task'], 's' => 5, 't' => 'n'];

        $sheet2Rows[] = buildRowXml($r2++, $row2, 21.0);
    }

    $r2++;
    $sheet2Rows[] = buildRowXml($r2, [
        2 => ['v' => 'Keterangan Kode: H = Hadir Tepat Waktu | T = Hadir Terlambat | I = Izin | S = Sakit | A = Alfa | - = Belum Absen', 's' => 13],
    ], 20.0);

    $cols2Xml = '<cols>'
        . '<col min="1" max="1" width="6" customWidth="1"/>'
        . '<col min="2" max="2" width="32" customWidth="1"/>';
    if ($totalCols2 >= 3) {
        $cols2Xml .= '<col min="3" max="' . $totalCols2 . '" width="8" customWidth="1"/>';
    }
    $cols2Xml .= '</cols>';

    $sheet2Xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        . '<sheetViews><sheetView showGridLines="1" workbookViewId="0"/></sheetViews>'
        . '<sheetFormatPr defaultRowHeight="20"/>'
        . $cols2Xml
        . '<sheetData>' . implode('', $sheet2Rows) . '</sheetData>'
        . '<mergeCells count="1"><mergeCell ref="A1:' . $lastCol2 . '1"/></mergeCells>'
        . '</worksheet>';

    $stylesXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        . '<fonts count="11">'
        .   '<font><sz val="11"/><color rgb="FF0F172A"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="12"/><color rgb="FF14532D"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FF14532D"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FF0F172A"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FF16A34A"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FFD97706"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FF2563EB"/><name val="Calibri"/></font>'
        .   '<font><b/><sz val="11"/><color rgb="FFDC2626"/><name val="Calibri"/></font>'
        .   '<font><sz val="11"/><color rgb="FF64748B"/><name val="Calibri"/></font>'
        .   '<font><i/><sz val="11"/><color rgb="FF94A3B8"/><name val="Calibri"/></font>'
        .   '<font><i/><sz val="11"/><color rgb="FFD97706"/><name val="Calibri"/></font>'
        . '</fonts>'
        . '<fills count="6">'
        .   '<fill><patternFill patternType="none"/></fill>'
        .   '<fill><patternFill patternType="gray125"/></fill>'
        .   '<fill><patternFill patternType="solid"><fgColor rgb="FFECFDF5"/></patternFill></fill>'
        .   '<fill><patternFill patternType="solid"><fgColor rgb="FFC6E0B4"/></patternFill></fill>'
        .   '<fill><patternFill patternType="solid"><fgColor rgb="FFB4C6E7"/></patternFill></fill>'
        .   '<fill><patternFill patternType="solid"><fgColor rgb="FFF8FAFC"/></patternFill></fill>'
        . '</fills>'
        . '<borders count="3">'
        .   '<border><left/><right/><top/><bottom/><diagonal/></border>'
        .   '<border>'
        .     '<left style="thin"><color rgb="FFCBD5E1"/></left>'
        .     '<right style="thin"><color rgb="FFCBD5E1"/></right>'
        .     '<top style="thin"><color rgb="FFCBD5E1"/></top>'
        .     '<bottom style="thin"><color rgb="FFCBD5E1"/></bottom>'
        .   '</border>'
        .   '<border>'
        .     '<left style="medium"><color rgb="FF16A34A"/></left>'
        .     '<right style="medium"><color rgb="FF16A34A"/></right>'
        .     '<top style="medium"><color rgb="FF16A34A"/></top>'
        .     '<bottom style="medium"><color rgb="FF16A34A"/></bottom>'
        .   '</border>'
        . '</borders>'
        . '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        . '<cellXfs count="17">'
        .   '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        .   '<xf numFmtId="0" fontId="1" fillId="2" borderId="2" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="2" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="3" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>'
        .   '<xf numFmtId="0" fontId="3" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center" wrapText="1"/></xf>'
        .   '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="3" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="4" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="5" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="6" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="7" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="8" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="9" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="10" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="6" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        .   '<xf numFmtId="0" fontId="7" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>'
        . '</cellXfs>'
        . '</styleSheet>';

    $contentTypesXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        . '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        . '<Default Extension="xml" ContentType="application/xml"/>'
        . '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        . '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        . '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        . '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        . '</Types>';

    $relsXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        . '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        . '</Relationships>';

    $workbookXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        . '<sheets>'
        . '<sheet name="Laporan Detail Harian" sheetId="1" r:id="rId1"/>'
        . '<sheet name="Rekap Matriks Bulanan" sheetId="2" r:id="rId2"/>'
        . '</sheets>'
        . '</workbook>';

    $workbookRelsXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        . '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
        . '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>'
        . '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        . '</Relationships>';

    $xlsxBinary = buildXlsxBinary([
        '[Content_Types].xml'        => $contentTypesXml,
        '_rels/.rels'                => $relsXml,
        'xl/workbook.xml'            => $workbookXml,
        'xl/_rels/workbook.xml.rels' => $workbookRelsXml,
        'xl/styles.xml'              => $stylesXml,
        'xl/worksheets/sheet1.xml'   => $sheet1Xml,
        'xl/worksheets/sheet2.xml'   => $sheet2Xml,
    ]);

    while (ob_get_level() > 0) {
        ob_end_clean();
    }

    $filename = "Laporan_Intern_{$startDate}_sd_{$endDate}.xlsx";
    applySecurityHeaders(false);
    header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    header("Content-Disposition: attachment; filename=\"{$filename}\"");
    header('Content-Length: ' . strlen($xlsxBinary));

    echo $xlsxBinary;
    exit;
} catch (Throwable $e) {
    error_log('Export XLSX error: ' . $e->getMessage());
    applySecurityHeaders(true);
    jsonResponse(false, 'Terjadi kesalahan saat mengekspor file Excel.', null, 500);
}