<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    applySecurityHeaders(true);
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

requireAuthenticatedRole($pdo, ['HRD', 'Admin'], true);

$period      = strtolower(trim((string) ($_GET['period'] ?? 'harian')));
$anchorDate  = trim((string) ($_GET['date'] ?? date('Y-m-d')));
$today       = date('Y-m-d');
$currentHour = (int) date('H');

if (!in_array($period, ['harian', 'mingguan', 'bulanan'], true)) {
    $period = 'harian';
}
if (!isStrictValidDate($anchorDate)) {
    $anchorDate = $today;
}
if ($anchorDate > $today) {
    $anchorDate = $today;
}

try {
    $stmtUsers = $pdo->query("SELECT id, nama_lengkap, email FROM users WHERE role = 'Intern' ORDER BY nama_lengkap ASC");
    $interns = $stmtUsers->fetchAll();
    $totalInterns = count($interns);

    $buckets = [];
    if ($period === 'harian') {
        $kpiStart = $anchorDate;
        $kpiEnd   = $anchorDate;

        $cursor = new DateTime($anchorDate);
        $tempBuckets = [];
        while (count($tempBuckets) < 7) {
            $dow = (int) $cursor->format('N');
            if ($dow <= 5) {
                $dStr = $cursor->format('Y-m-d');
                $tempBuckets[] = [
                    'key'        => $dStr,
                    'label'      => $cursor->format('d/m'),
                    'full_label' => $cursor->format('d M Y'),
                    'start_date' => $dStr,
                    'end_date'   => $dStr,
                ];
            }
            $cursor->modify('-1 day');
        }
        $buckets = array_reverse($tempBuckets);
    } elseif ($period === 'mingguan') {
        $anchorDt = new DateTime($anchorDate);
        $dow = (int) $anchorDt->format('N');
        $mondayThisWeek = (clone $anchorDt)->modify('-' . ($dow - 1) . ' days');
        $fridayThisWeek = (clone $mondayThisWeek)->modify('+4 days');

        $kpiStart = $mondayThisWeek->format('Y-m-d');
        $kpiEnd   = $fridayThisWeek->format('Y-m-d') > $today
            ? $today
            : $fridayThisWeek->format('Y-m-d');

        for ($i = 3; $i >= 0; $i--) {
            $wStart = (clone $mondayThisWeek)->modify('-' . ($i * 7) . ' days');
            $wEnd   = (clone $wStart)->modify('+4 days');
            $effectiveEnd = $wEnd->format('Y-m-d') > $today ? new DateTime($today) : $wEnd;

            $buckets[] = [
                'key'        => 'W' . (4 - $i),
                'label'      => $wStart->format('d/m') . '-' . $wEnd->format('d/m'),
                'full_label' => 'Minggu ' . $wStart->format('d M') . ' - ' . $wEnd->format('d M Y'),
                'start_date' => $wStart->format('Y-m-d'),
                'end_date'   => $effectiveEnd->format('Y-m-d'),
            ];
        }
    } else {
        $anchorMonth  = new DateTime(substr($anchorDate, 0, 7) . '-01');
        $lastDayMonth = (clone $anchorMonth)->modify('last day of this month');

        $kpiStart = $anchorMonth->format('Y-m-d');
        $kpiEnd   = $lastDayMonth->format('Y-m-d') > $today
            ? $today
            : $lastDayMonth->format('Y-m-d');

        $monthNames = [
            1 => 'Jan', 2 => 'Feb', 3 => 'Mar', 4 => 'Apr',
            5 => 'Mei', 6 => 'Jun', 7 => 'Jul', 8 => 'Agu',
            9 => 'Sep', 10 => 'Okt', 11 => 'Nov', 12 => 'Des'
        ];
        for ($i = 5; $i >= 0; $i--) {
            $mStart = (clone $anchorMonth)->modify("-{$i} months");
            $mEnd   = (clone $mStart)->modify('last day of this month');
            if ($mEnd->format('Y-m-d') > $today) {
                $mEnd = new DateTime($today);
            }
            $mNum = (int) $mStart->format('n');
            $buckets[] = [
                'key'        => $mStart->format('Y-m'),
                'label'      => $monthNames[$mNum],
                'full_label' => $monthNames[$mNum] . ' ' . $mStart->format('Y'),
                'start_date' => $mStart->format('Y-m-d'),
                'end_date'   => $mEnd->format('Y-m-d'),
            ];
        }
    }

    $chartStart = $buckets[0]['start_date'];
    $chartEnd   = $buckets[count($buckets) - 1]['end_date'];

    $fetchStart = min($chartStart, $kpiStart);
    $fetchEnd   = max($chartEnd, $kpiEnd);

    $attendanceMap = [];
    $taskMapByDateUser = [];

    if ($fetchStart <= $fetchEnd) {
        $stmtAtt = $pdo->prepare("
            SELECT user_id, attendance_date, status
            FROM attendances
            WHERE attendance_date BETWEEN :start_date AND :end_date
        ");
        $stmtAtt->execute([
            ':start_date' => $fetchStart,
            ':end_date'   => $fetchEnd,
        ]);
        foreach ($stmtAtt->fetchAll() as $row) {
            $attendanceMap[$row['attendance_date']][(int) $row['user_id']] = $row['status'];
        }

        $stmtTask = $pdo->prepare("
            SELECT user_id, task_date
            FROM daily_tasks
            WHERE task_date BETWEEN :start_date AND :end_date
        ");
        $stmtTask->execute([
            ':start_date' => $fetchStart,
            ':end_date'   => $fetchEnd,
        ]);
        foreach ($stmtTask->fetchAll() as $row) {
            $uid = (int) $row['user_id'];
            $tDate = $row['task_date'];
            $taskMapByDateUser[$tDate][$uid] = ($taskMapByDateUser[$tDate][$uid] ?? 0) + 1;
        }
    }

    $traffic = [];
    foreach ($buckets as $b) {
        $bTepatWaktu = 0;
        $bTerlambat  = 0;
        $bIzinSakit  = 0;
        $bAlfa       = 0;
        $bTasks      = 0;

        if ($b['start_date'] <= $b['end_date']) {
            $cur = new DateTime($b['start_date']);
            $end = new DateTime($b['end_date']);

            while ($cur <= $end) {
                $dow = (int) $cur->format('N');
                if ($dow <= 5) {
                    $dStr = $cur->format('Y-m-d');
                    foreach ($interns as $intern) {
                        $uid = (int) $intern['id'];
                        $rawStatus = $attendanceMap[$dStr][$uid] ?? null;
                        $bTasks += ($taskMapByDateUser[$dStr][$uid] ?? 0);

                        if ($rawStatus === 'Tepat Waktu') {
                            $bTepatWaktu++;
                        } elseif ($rawStatus === 'Terlambat') {
                            $bTerlambat++;
                        } elseif (in_array($rawStatus, ['Izin', 'Sakit'], true)) {
                            $bIzinSakit++;
                        } elseif ($rawStatus === 'Alfa') {
                            $bAlfa++;
                        } elseif ($dStr < $today) {
                            $bAlfa++;
                        } elseif ($dStr === $today && $currentHour >= 17) {
                            $bAlfa++;
                        }
                    }
                }
                $cur->modify('+1 day');
            }
        }

        $traffic[] = [
            'label'       => $b['label'],
            'full_label'  => $b['full_label'],
            'tepat_waktu' => $bTepatWaktu,
            'terlambat'   => $bTerlambat,
            'hadir'       => $bTepatWaktu + $bTerlambat,
            'izin_sakit'  => $bIzinSakit,
            'alfa'        => $bAlfa,
            'tasks'       => $bTasks,
        ];
    }

    $internStats = [];
    foreach ($interns as $intern) {
        $uid = (int) $intern['id'];
        $internStats[$uid] = [
            'user_id'      => $uid,
            'nama_lengkap' => $intern['nama_lengkap'],
            'email'        => $intern['email'],
            'hadir'        => 0,
            'tepat_waktu'  => 0,
            'terlambat'    => 0,
            'izin_sakit'   => 0,
            'alfa'         => 0,
            'total_days'   => 0,
            'total_tasks'  => 0,
        ];
    }

    $sumTepatWaktu = 0;
    $sumTerlambat  = 0;
    $sumIzinSakit  = 0;
    $sumAlfa       = 0;
    $sumBelumAbsen = 0;
    $sumWorkSlots  = 0;
    $kpiTotalTasks = 0;

    if ($kpiStart <= $kpiEnd) {
        $cur = new DateTime($kpiStart);
        $end = new DateTime($kpiEnd);

        while ($cur <= $end) {
            $dow = (int) $cur->format('N');
            if ($dow <= 5) {
                $dStr = $cur->format('Y-m-d');
                foreach ($interns as $intern) {
                    $uid = (int) $intern['id'];
                    $rawStatus = $attendanceMap[$dStr][$uid] ?? null;
                    $tCount = $taskMapByDateUser[$dStr][$uid] ?? 0;

                    $internStats[$uid]['total_tasks'] += $tCount;
                    $kpiTotalTasks += $tCount;

                    if ($rawStatus === 'Tepat Waktu') {
                        $sumTepatWaktu++;
                        $sumWorkSlots++;
                        $internStats[$uid]['hadir']++;
                        $internStats[$uid]['tepat_waktu']++;
                        $internStats[$uid]['total_days']++;
                    } elseif ($rawStatus === 'Terlambat') {
                        $sumTerlambat++;
                        $sumWorkSlots++;
                        $internStats[$uid]['hadir']++;
                        $internStats[$uid]['terlambat']++;
                        $internStats[$uid]['total_days']++;
                    } elseif (in_array($rawStatus, ['Izin', 'Sakit'], true)) {
                        $sumIzinSakit++;
                        $sumWorkSlots++;
                        $internStats[$uid]['izin_sakit']++;
                        $internStats[$uid]['total_days']++;
                    } elseif ($rawStatus === 'Alfa' || $dStr < $today) {
                        $sumAlfa++;
                        $sumWorkSlots++;
                        $internStats[$uid]['alfa']++;
                        $internStats[$uid]['total_days']++;
                    } elseif ($dStr === $today && $currentHour >= 17) {
                        $sumAlfa++;
                        $sumWorkSlots++;
                        $internStats[$uid]['alfa']++;
                        $internStats[$uid]['total_days']++;
                    } elseif ($dStr === $today && $currentHour < 17) {
                        $sumBelumAbsen++;
                    }
                }
            }
            $cur->modify('+1 day');
        }
    }

    $totalHadir = $sumTepatWaktu + $sumTerlambat;
    $attendanceRate = $sumWorkSlots > 0
        ? round(($totalHadir / $sumWorkSlots) * 100, 1)
        : 0.0;

    $internList = [];
    foreach ($internStats as $st) {
        $rate = $st['total_days'] > 0
            ? round(($st['hadir'] / $st['total_days']) * 100, 1)
            : 0.0;
        $st['attendance_rate'] = $rate;
        $internList[] = $st;
    }

    usort($internList, function ($a, $b) {
        if ($b['attendance_rate'] === $a['attendance_rate']) {
            return $b['total_tasks'] <=> $a['total_tasks'];
        }
        return $b['attendance_rate'] <=> $a['attendance_rate'];
    });

    jsonResponse(true, 'Statistik dashboard berhasil dimuat.', [
        'period'           => $period,
        'kpi_start_date'   => $kpiStart,
        'kpi_end_date'     => $kpiEnd,
        'chart_start_date' => $chartStart,
        'chart_end_date'   => $chartEnd,
        'start_date'       => $chartStart,
        'end_date'         => $chartEnd,
        'summary'          => [
            'total_interns'   => $totalInterns,
            'attendance_rate' => $attendanceRate,
            'total_hadir'     => $totalHadir,
            'tepat_waktu'     => $sumTepatWaktu,
            'terlambat'       => $sumTerlambat,
            'izin_sakit'      => $sumIzinSakit,
            'alfa'            => $sumAlfa,
            'belum_absen'     => $sumBelumAbsen,
            'total_tasks'     => $kpiTotalTasks,
        ],
        'traffic'          => $traffic,
        'interns'          => $internList,
    ], 200);
} catch (Throwable $e) {
    error_log('Dashboard stats error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan saat memuat statistik dashboard.', null, 500);
}