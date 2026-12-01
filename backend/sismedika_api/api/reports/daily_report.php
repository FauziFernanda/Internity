<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    applySecurityHeaders(true);
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

requireAuthenticatedRole($pdo, ['HRD', 'Admin'], true);

$date  = trim((string) ($_GET['date'] ?? date('Y-m-d')));
$today = date('Y-m-d');

if (!isStrictValidDate($date)) {
    $date = $today;
}

try {
    $stmtUsers = $pdo->query("
        SELECT id, nama_lengkap, email
        FROM users
        WHERE role = 'Intern'
        ORDER BY nama_lengkap ASC
    ");
    $interns = $stmtUsers->fetchAll();

    $stmtAtt = $pdo->prepare("
        SELECT id, user_id, clock_in_time, clock_out_time, status
        FROM attendances
        WHERE attendance_date = :att_date
    ");
    $stmtAtt->execute([':att_date' => $date]);
    $attMap = [];
    foreach ($stmtAtt->fetchAll() as $row) {
        $attMap[(int) $row['user_id']] = $row;
    }

    $stmtTask = $pdo->prepare("
        SELECT id, user_id, title, description, attachment_name,
               (attachment_base64 IS NOT NULL AND attachment_base64 <> '') AS has_attachment,
               created_at
        FROM daily_tasks
        WHERE task_date = :task_date
    ");
    $stmtTask->execute([':task_date' => $date]);
    $taskMap = [];
    foreach ($stmtTask->fetchAll() as $row) {
        $taskMap[(int) $row['user_id']] = $row;
    }

    $items = [];
    $hadirCount = 0;
    $izinCount  = 0;
    $sakitCount = 0;
    $alfaCount  = 0;

    foreach ($interns as $intern) {
        $uid  = (int) $intern['id'];
        $att  = $attMap[$uid] ?? null;
        $task = $taskMap[$uid] ?? null;

        $displayStatus = 'Alfa';
        $rawStatus     = 'Alfa';
        $clockIn       = null;
        $clockOut      = null;

        if ($att !== null) {
            $rawStatus = $att['status'];
            if (in_array($rawStatus, ['Tepat Waktu', 'Terlambat'], true)) {
                $displayStatus = 'Hadir';
                $hadirCount++;
            } elseif ($rawStatus === 'Izin') {
                $displayStatus = 'Izin';
                $izinCount++;
            } elseif ($rawStatus === 'Sakit') {
                $displayStatus = 'Sakit';
                $sakitCount++;
            } else {
                $displayStatus = 'Alfa';
                $alfaCount++;
            }
            $clockIn  = $att['clock_in_time'] ? substr($att['clock_in_time'], 0, 5) : null;
            $clockOut = $att['clock_out_time'] ? substr($att['clock_out_time'], 0, 5) : null;
        } else {
            if ($date === $today && (int) date('H') < 17) {
                $displayStatus = 'Belum Absen';
                $rawStatus     = 'Belum Absen';
            } else {
                $displayStatus = 'Alfa';
                $rawStatus     = 'Alfa';
                $alfaCount++;
            }
        }

        $items[] = [
            'user_id'           => $uid,
            'nama_lengkap'      => $intern['nama_lengkap'],
            'email'             => $intern['email'],
            'attendance_status' => $displayStatus,
            'raw_status'        => $rawStatus,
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

    jsonResponse(true, 'Laporan harian berhasil dimuat.', [
        'date'        => $date,
        'items'       => $items,
        'hadir_count' => $hadirCount,
        'izin_count'  => $izinCount,
        'sakit_count' => $sakitCount,
        'alfa_count'  => $alfaCount,
    ], 200);
} catch (Throwable $e) {
    error_log('Daily report error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan saat memuat laporan harian.', null, 500);
}