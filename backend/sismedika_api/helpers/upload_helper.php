<?php

function decodeBase64Upload(string $encoded, int $maxBytes): ?string
{
    $encoded = trim($encoded);
    if ($encoded === '' || strlen($encoded) > (int) ceil($maxBytes * 4 / 3) + 512) {
        return null;
    }

    if (strncmp($encoded, 'data:', 5) === 0) {
        if (!preg_match('/^data:[^;,]+;base64,(.*)$/s', $encoded, $matches)) {
            return null;
        }
        $encoded = $matches[1];
    }

    $decoded = base64_decode($encoded, true);
    if ($decoded === false || strlen($decoded) > $maxBytes) {
        return null;
    }

    return $decoded;
}

function sanitizeUploadFilename(string $filename): ?string
{
    $filename = str_replace('\\', '/', trim($filename));
    $filename = basename($filename);
    if ($filename === '' || $filename === '.' || $filename === '..') {
        return null;
    }

    $filename = preg_replace('/[^A-Za-z0-9._-]/', '_', $filename);
    return $filename !== '' && $filename !== '.' && $filename !== '..' ? $filename : null;
}

function isValidDocumentUpload(string $bytes, string $extension): bool
{
    if ($extension === 'pdf') {
        return strncmp($bytes, '%PDF-', 5) === 0;
    }

    if ($extension === 'doc') {
        return strncmp($bytes, "\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1", 8) === 0;
    }

    if ($extension !== 'docx' || strncmp($bytes, "PK\x03\x04", 4) !== 0) {
        return false;
    }

    $eocdPosition = strrpos($bytes, "PK\x05\x06");
    if ($eocdPosition === false || strlen($bytes) - $eocdPosition < 22) {
        return false;
    }

    $eocd = substr($bytes, $eocdPosition, 22);
    $entries = unpack('vcount', substr($eocd, 10, 2));
    $directorySize = unpack('Vsize', substr($eocd, 12, 4));
    $directoryOffset = unpack('Voffset', substr($eocd, 16, 4));
    if ($entries === false || $directorySize === false || $directoryOffset === false
        || $directoryOffset['offset'] + $directorySize['size'] > $eocdPosition) {
        return false;
    }

    $position = $directoryOffset['offset'];
    $directoryEnd = $position + $directorySize['size'];
    $requiredEntries = [];
    for ($index = 0; $index < $entries['count']; $index++) {
        if ($position + 46 > $directoryEnd || substr($bytes, $position, 4) !== "PK\x01\x02") {
            return false;
        }

        $header = substr($bytes, $position, 46);
        $nameLength = unpack('vlength', substr($header, 28, 2));
        $extraLength = unpack('vlength', substr($header, 30, 2));
        $commentLength = unpack('vlength', substr($header, 32, 2));
        if ($nameLength === false || $extraLength === false || $commentLength === false) {
            return false;
        }

        $entryLength = 46 + $nameLength['length'] + $extraLength['length'] + $commentLength['length'];
        if ($position + $entryLength > $directoryEnd) {
            return false;
        }
        $name = substr($bytes, $position + 46, $nameLength['length']);
        if ($name === '[Content_Types].xml' || $name === 'word/document.xml') {
            $requiredEntries[$name] = true;
        }
        $position += $entryLength;
    }

    return isset($requiredEntries['[Content_Types].xml'], $requiredEntries['word/document.xml']);
}

function isValidImageUpload(string $bytes, array $allowedMimeTypes): bool
{
    $image = @getimagesizefromstring($bytes);
    return is_array($image) && in_array($image['mime'] ?? '', $allowedMimeTypes, true);
}
