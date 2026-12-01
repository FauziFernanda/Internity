<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
date_default_timezone_set('Asia/Jakarta');

$user = requireAuthenticatedRole($pdo, ['Intern'], true);

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$userId    = (int) $user['id'];
$startDate = inputString($_GET['start_date'] ?? null);
$endDate   = inputString($_GET['end_date'] ?? null);
$pageValue = filter_var($_GET['page'] ?? 1, FILTER_VALIDATE_INT);
$limitValue = filter_var($_GET['limit'] ?? 5, FILTER_VALIDATE_INT);
$page = max(1, $pageValue === false ? 1 : $pageValue);
$limit = max(1, min(50, $limitValue === false ? 5 : $limitValue));

$today = date('Y-m-d');
if ($startDate === '' || !isStrictValidDate($startDate)) {
    $startDate = date('Y-m-01');
}
if ($endDate === '' || !isStrictValidDate($endDate)) {
    $endDate = $today;
}

if ($startDate > $endDate) {
    [$startDate, $endDate] = [$endDate, $startDate];
}

// Batasi tanggal akhir maksimal sampai hari ini agar hari esok tidak dihitung Alfa
$effectiveEndDate = $endDate > $today ? $today : $endDate;

try {
    // 1. Ambil seluruh record presensi user dalam rentang tanggal
    $stmtAtt = $pdo->prepare("
        SELECT id, attendance_date, clock_in_time, clock_out_time, status
        FROM attendances
        WHERE user_id = :user_id
          AND attendance_date BETWEEN :start_date AND :end_date
    ");
    $stmtAtt->execute([
        ':user_id'    => $userId,
        ':start_date' => $startDate,
        ':end_date'   => $effectiveEndDate,
    ]);
    $attendanceMap = [];
    foreach ($stmtAtt->fetchAll() as $row) {
        $attendanceMap[$row['attendance_date']] = $row;
    }

    // 2. Ambil seluruh record tugas harian user dalam rentang tanggal
    $stmtTask = $pdo->prepare("
        SELECT id, task_date, title, description, attachment_name,
               (attachment_base64 IS NOT NULL AND attachment_base64 <> '') AS has_attachment,
               created_at
        FROM daily_tasks
        WHERE user_id = :user_id
          AND task_date BETWEEN :start_date AND :end_date
    ");
    $stmtTask->execute([
        ':user_id'    => $userId,
        ':start_date' => $startDate,
        ':end_date'   => $effectiveEndDate,
    ]);
    $taskMap = [];
    foreach ($stmtTask->fetchAll() as $row) {
        $taskMap[$row['task_date']] = $row;
    }

    // 3. Susun daftar hari kerja (Senin - Jumat) dari terbaru ke terlama
    $allWorkdays = [];
    if ($startDate <= $effectiveEndDate) {
        $cursor = new DateTime($effectiveEndDate);
        $limitStart = new DateTime($startDate);

        while ($cursor >= $limitStart) {
            $dayOfWeek = (int) $cursor->format('N'); // 1 (Senin) s/d 7 (Minggu)
            if ($dayOfWeek <= 5) {
                $dateStr = $cursor->format('Y-m-d');
                $att = $attendanceMap[$dateStr] ?? null;
                $task = $taskMap[$dateStr] ?? null;

                $displayStatus = 'Alfa';
                $clockIn = null;
                $clockOut = null;

                if ($att !== null) {
                    $rawStatus = $att['status'];
                    if ($rawStatus === 'Tepat Waktu' || $rawStatus === 'Terlambat') {
                        $displayStatus = 'Hadir';
                    } else {
                        $displayStatus = $rawStatus; // Izin, Sakit, atau Alfa
                    }
                    $clockIn = $att['clock_in_time'] ? substr($att['clock_in_time'], 0, 5) : null;
                    $clockOut = $att['clock_out_time'] ? substr($att['clock_out_time'], 0, 5) : null;
                } elseif ($dateStr === $today) {
                    $displayStatus = 'Belum Absen';
                }

                $allWorkdays[] = [
                    'date'              => $dateStr,
                    'attendance_status' => $displayStatus,
                    'clock_in_time'     => $clockIn,
                    'clock_out_time'    => $clockOut,
                    'has_task'          => $task !== null,
                    'task'              => $task !== null ? [
                        'id'              => (int) $task['id'],
                        'title'           => $task['title'],
                        'description'     => $task['description'],
                        'attachment_name' => $task['attachment_name'],
                        'has_attachment'  => (bool) $task['has_attachment'],
                        'created_at'      => $task['created_at'],
                    ] : null,
                ];
            }
            $cursor->modify('-1 day');
        }
    }

    // 4. Hitung pagination
    $totalItems = count($allWorkdays);
    $totalPages = max(1, (int) ceil($totalItems / $limit));
    if ($page > $totalPages) {
        $page = $totalPages;
    }
    $offset = ($page - 1) * $limit;
    $pagedItems = array_slice($allWorkdays, $offset, $limit);

    jsonResponse(true, 'Daftar riwayat tugas berhasil dimuat.', [
        'items'       => $pagedItems,
        'page'        => $page,
        'limit'       => $limit,
        'total_items' => $totalItems,
        'total_pages' => $totalPages,
        'start_date'  => $startDate,
        'end_date'    => $effectiveEndDate,
    ], 200);
} catch (Exception $e) {
    error_log('Task list error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}