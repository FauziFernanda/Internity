<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
date_default_timezone_set('Asia/Jakarta');

$user = requireAuthenticatedRole($pdo, ['Intern', 'HRD', 'Admin'], true);

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$taskId = filter_var($_GET['task_id'] ?? null, FILTER_VALIDATE_INT);
$taskId = $taskId === false ? 0 : (int) $taskId;
$userId = (int) $user['id'];

if ($taskId <= 0) {
    jsonResponse(false, 'Parameter task_id tidak valid.', null, 400);
}

try {
    $sql = "
        SELECT id, user_id, attendance_id, task_date, title, description,
               attachment_name, attachment_base64, created_at
        FROM daily_tasks
        WHERE id = :id";
    $params = [':id' => $taskId];
    if ($user['role'] === 'Intern') {
        $sql .= ' AND user_id = :user_id';
        $params[':user_id'] = $userId;
    }
    $sql .= ' LIMIT 1';
    $stmt = $pdo->prepare($sql);
    $stmt->execute($params);
    $task = $stmt->fetch();

    if (!$task) {
        jsonResponse(false, 'Detail pekerjaan tidak ditemukan.', null, 404);
    }

    jsonResponse(true, 'Detail pekerjaan berhasil dimuat.', [
        'task' => $task,
    ], 200);
} catch (PDOException $e) {
    error_log('Task detail database error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}