<?php

declare(strict_types=1);

namespace App\Support;

final class Response
{
    /** @param mixed $data */
    public static function json(mixed $data, int $statusCode = 200): never
    {
        http_response_code($statusCode);
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        exit;
    }

    /** @param mixed $data */
    public static function success(mixed $data = null, string $message = 'OK', int $statusCode = 200): never
    {
        self::json([
            'success' => true,
            'message' => $message,
            'data'    => $data,
        ], $statusCode);
    }

    /** @param array<string, mixed> $details */
    public static function error(string $message, int $statusCode = 400, array $details = []): never
    {
        $payload = [
            'success' => false,
            'error'   => $message,
        ];

        if ($details !== []) {
            $payload['details'] = $details;
        }

        self::json($payload, $statusCode);
    }
}
