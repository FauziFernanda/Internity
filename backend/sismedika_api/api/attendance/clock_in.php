<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
require_once __DIR__ . '/../../helpers/upload_helper.php';
date_default_timezone_set('Asia/Jakarta');

$user = requireAuthenticatedRole($pdo, ['Intern'], true);

// Koordinat acuan kantor & radius toleransi geofence
const OFFICE_LAT = -6.3064587;
const OFFICE_LNG = 106.6853194;
const GEOFENCE_RADIUS_METERS = 50.0;
const WORK_START_TIME = '08:00:00';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$input = json_decode(file_get_contents('php://input'), true);
if (!is_array($input)) {
    $input = $_POST;
}

$userId        = (int) $user['id'];
$latRaw = $input['latitude'] ?? null;
$lngRaw = $input['longitude'] ?? null;
$lat = is_numeric($latRaw) && !is_bool($latRaw) ? (float) $latRaw : null;
$lng = is_numeric($lngRaw) && !is_bool($lngRaw) ? (float) $lngRaw : null;
$justification = inputString($input['justification'] ?? null);
$selfieBase64 = inputString($input['selfie_base64'] ?? null);

if ($lat === null || $lng === null || !is_finite($lat) || !is_finite($lng)
    || $lat < -90 || $lat > 90 || $lng < -180 || $lng > 180) {
    jsonResponse(false, 'Titik koordinat GPS tidak valid.', null, 400);
}

if (strlen($justification) > 2000) {
    jsonResponse(false, 'Alasan di luar kantor terlalu panjang.', null, 400);
}

$storedSelfie = null;
if ($selfieBase64 !== '') {
    $selfieBytes = decodeBase64Upload($selfieBase64, 5 * 1024 * 1024);
    if ($selfieBytes === null || !isValidImageUpload($selfieBytes, ['image/jpeg', 'image/png'])) {
        jsonResponse(false, 'Foto selfie harus berupa JPG atau PNG dengan ukuran maksimal 5 MB.', null, 400);
    }
    $storedSelfie = base64_encode($selfieBytes);
}

// Hitung jarak menggunakan rumus Haversine (dalam satuan meter)
function calculateDistanceMeters(float $lat1, float $lon1, float $lat2, float $lon2): float
{
    $earthRadius = 6371000.0;
    $dLat = deg2rad($lat2 - $lat1);
    $dLon = deg2rad($lon2 - $lon1);
    $a = sin($dLat / 2) * sin($dLat / 2) +
         cos(deg2rad($lat1)) * cos(deg2rad($lat2)) *
         sin($dLon / 2) * sin($dLon / 2);
    $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
    return round($earthRadius * $c, 2);
}

try {
    $today = date('Y-m-d');
    $nowTime = date('H:i:s');

    // Cek apakah sudah pernah absen / izin hari ini
    $checkStmt = $pdo->prepare("SELECT id, status FROM attendances WHERE user_id = :user_id AND attendance_date = :today LIMIT 1");
    $checkStmt->execute([':user_id' => $userId, ':today' => $today]);
    $existing = $checkStmt->fetch();

    if ($existing) {
        jsonResponse(false, "Anda sudah mencatat kehadiran hari ini dengan status: {$existing['status']}.", null, 409);
    }

    $distanceMeters = calculateDistanceMeters($lat, $lng, OFFICE_LAT, OFFICE_LNG);
    $isOutside = $distanceMeters > GEOFENCE_RADIUS_METERS ? 1 : 0;

    // Jika di luar area kantor, wajib menyertakan alasan & foto selfie Base64
    if ($isOutside === 1) {
        if ($justification === '') {
            jsonResponse(false, 'Alasan di luar kantor wajib diisi.', null, 400);
        }
        if ($selfieBase64 === '') {
            jsonResponse(false, 'Foto wajah di lokasi (selfie) wajib dilampirkan.', null, 400);
        }
    }

    // Tentukan status tepat waktu atau terlambat (batas 08:00:59 WIB)
    $status = (strtotime($nowTime) <= strtotime('08:00:59')) ? 'Tepat Waktu' : 'Terlambat';

    $insertStmt = $pdo->prepare("
        INSERT INTO attendances (
            user_id, attendance_date, clock_in_time, status,
            is_outside_office, latitude, longitude, distance_meters,
            justification, selfie_base64
        ) VALUES (
            :user_id, :attendance_date, :clock_in_time, :status,
            :is_outside_office, :latitude, :longitude, :distance_meters,
            :justification, :selfie_base64
        )
    ");

    $insertStmt->execute([
        ':user_id'           => $userId,
        ':attendance_date'   => $today,
        ':clock_in_time'     => $nowTime,
        ':status'            => $status,
        ':is_outside_office' => $isOutside,
        ':latitude'          => $lat,
        ':longitude'         => $lng,
        ':distance_meters'   => $distanceMeters,
        ':justification'     => $justification !== '' ? $justification : null,
        ':selfie_base64'     => $storedSelfie,
    ]);

    jsonResponse(true, 'Clock In berhasil dicatat.', [
        'id'                => (int) $pdo->lastInsertId(),
        'attendance_date'   => $today,
        'clock_in_time'     => $nowTime,
        'status'            => $status,
        'is_outside_office' => $isOutside,
        'distance_meters'   => $distanceMeters,
    ], 201);
} catch (PDOException $e) {
    error_log('Clock In database error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}