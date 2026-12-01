<?php

declare(strict_types=1);

namespace App\Support;

final class Request
{
    private ?array $parsedBody = null;
    private ?array $user = null;
    private ?string $bearerToken = null;

    public function method(): string
    {
        return strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
    }

    public function path(): string
    {
        $uri = $_SERVER['REQUEST_URI'] ?? '/';
        $path = parse_url($uri, PHP_URL_PATH);
        if (!is_string($path) || $path === '') {
            return '/';
        }

        // Normaliza barras finais (exceto '/')
        $normalized = rtrim($path, '/');
        return $normalized === '' ? '/' : $normalized;
    }

    public function query(string $key, ?string $default = null): ?string
    {
        if (!isset($_GET[$key])) {
            return $default;
        }
        return is_scalar($_GET[$key]) ? trim((string) $_GET[$key]) : $default;
    }

    public function queryInt(string $key, ?int $default = null): ?int
    {
        $val = $this->query($key);
        if ($val === null || $val === '' || !is_numeric($val)) {
            return $default;
        }
        return (int) $val;
    }

    /** @return array<string, mixed> */
    public function body(): array
    {
        if ($this->parsedBody !== null) {
            return $this->parsedBody;
        }

        $raw = file_get_contents('php://input');
        if ($raw === false || trim($raw) === '') {
            $this->parsedBody = !empty($_POST) ? $_POST : [];
            return $this->parsedBody;
        }

        $decoded = json_decode($raw, true);
        if (json_last_error() !== JSON_ERROR_NONE || !is_array($decoded)) {
            throw new HttpException(400, 'Corpo da requisicao JSON invalido.');
        }

        $this->parsedBody = $decoded;
        return $this->parsedBody;
    }

    public function header(string $name): ?string
    {
        $target = strtolower($name);

        if (function_exists('getallheaders')) {
            foreach (getallheaders() as $key => $value) {
                if (strtolower((string) $key) === $target) {
                    return is_string($value) ? trim($value) : null;
                }
            }
        }

        $serverKey = 'HTTP_' . strtoupper(str_replace('-', '_', $name));
        if (isset($_SERVER[$serverKey]) && is_string($_SERVER[$serverKey])) {
            return trim($_SERVER[$serverKey]);
        }

        if ($target === 'authorization') {
            foreach (['REDIRECT_HTTP_AUTHORIZATION', 'HTTP_AUTHORIZATION'] as $altKey) {
                if (isset($_SERVER[$altKey]) && is_string($_SERVER[$altKey]) && $_SERVER[$altKey] !== '') {
                    return trim($_SERVER[$altKey]);
                }
            }
        }

        return null;
    }

    public function bearerToken(): ?string
    {
        if ($this->bearerToken !== null) {
            return $this->bearerToken;
        }

        $auth = $this->header('Authorization');
        if ($auth === null) {
            return null;
        }

        if (preg_match('/^Bearer\s+(.+)$/i', $auth, $matches) === 1) {
            $this->bearerToken = trim($matches[1]);
            return $this->bearerToken;
        }

        return null;
    }

    /** @param array<string, mixed> $user */
    public function setUser(array $user, string $token): void
    {
        $this->user = $user;
        $this->bearerToken = $token;
    }

    /** @return array<string, mixed> */
    public function user(): array
    {
        if ($this->user === null) {
            throw new HttpException(401, 'Usuario nao autenticado.');
        }
        return $this->user;
    }

    public function userId(): int
    {
        return (int) $this->user()['id'];
    }
}
