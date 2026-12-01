<?php

declare(strict_types=1);

namespace App\Controllers;

use App\Config\Database;
use App\Support\Request;
use App\Support\Response;

final class HealthController
{
    public function index(Request $request): never
    {
        Response::success([
            'service'   => 'VerdeChat REST API',
            'php'       => PHP_VERSION,
            'timestamp' => gmdate('Y-m-d\TH:i:s\Z'),
        ], 'API online.');
    }

    public function health(Request $request): never
    {
        $dbConnected = false;
        $dbError = null;

        try {
            $pdo = Database::getConnection();
            $pdo->query('SELECT 1');
            $dbConnected = true;
        } catch (\Throwable $e) {
            $dbError = $e->getMessage();
        }

        $status = $dbConnected ? 200 : 503;

        Response::json([
            'success' => $dbConnected,
            'message' => $dbConnected ? 'API e MySQL operacionais.' : 'API online, mas sem conexao com o MySQL.',
            'data'    => [
                'status'       => $dbConnected ? 'healthy' : 'degraded',
                'php_version'  => PHP_VERSION,
                'db_connected' => $dbConnected,
                'db_error'     => $dbError,
                'timestamp'    => gmdate('Y-m-d\TH:i:s\Z'),
            ],
        ], $status);
    }
}
