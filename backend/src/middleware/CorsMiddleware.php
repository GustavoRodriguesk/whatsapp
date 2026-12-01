<?php

declare(strict_types=1);

namespace App\Middleware;

use App\Config\Config;
use App\Support\Request;

final class CorsMiddleware
{
    public static function handle(Request $request): void
    {
        $allowedOrigins = Config::get('CORS_ALLOWED_ORIGINS', '*') ?? '*';
        $origin = $request->header('Origin');

        if ($allowedOrigins === '*') {
            header('Access-Control-Allow-Origin: *');
        } elseif ($origin !== null) {
            $list = array_map('trim', explode(',', $allowedOrigins));
            if (in_array($origin, $list, true)) {
                header("Access-Control-Allow-Origin: {$origin}");
                header('Vary: Origin');
            }
        }

        header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
        header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, Accept');
        header('Access-Control-Max-Age: 86400');

        if ($request->method() === 'OPTIONS') {
            http_response_code(204);
            exit;
        }
    }
}
