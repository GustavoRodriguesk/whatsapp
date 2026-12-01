<?php

declare(strict_types=1);

namespace App\Config;

use PDO;
use PDOException;
use RuntimeException;

final class Database
{
    private static ?PDO $connection = null;

    public static function getConnection(): PDO
    {
        if (self::$connection !== null) {
            return self::$connection;
        }

        $host = Config::get('DB_HOST');
        $port = Config::get('DB_PORT', '3306');
        $dbName = Config::get('DB_DATABASE');
        $username = Config::get('DB_USERNAME');
        $password = Config::get('DB_PASSWORD', '') ?? '';
        $charset = Config::get('DB_CHARSET', 'utf8mb4');

        if ($host === null || $dbName === null || $username === null) {
            throw new RuntimeException(
                'Variaveis de ambiente do banco de dados nao configuradas (DB_HOST, DB_DATABASE, DB_USERNAME).'
            );
        }

        $dsn = sprintf(
            'mysql:host=%s;port=%s;dbname=%s;charset=%s',
            $host,
            $port,
            $dbName,
            $charset
        );

        $options = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_TIMEOUT            => 10,
        ];

        $sslCa = Config::get('DB_SSL_CA');
        if ($sslCa !== null && is_file($sslCa)) {
            $options[PDO::MYSQL_ATTR_SSL_CA] = $sslCa;
            $sslVerify = strtolower((string) Config::get('DB_SSL_VERIFY', 'true')) === 'true';
            if (defined('PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT')) {
                $options[PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT] = $sslVerify;
            }
        }

        try {
            $pdo = new PDO($dsn, $username, $password, $options);
            $pdo->exec("SET NAMES {$charset} COLLATE {$charset}_unicode_ci");
            $pdo->exec("SET time_zone = '+00:00'");
            self::$connection = $pdo;
            return self::$connection;
        } catch (PDOException $e) {
            throw new RuntimeException('Falha na conexao com o banco de dados MySQL.', 500, $e);
        }
    }

    public static function resetConnection(): void
    {
        self::$connection = null;
    }
}
