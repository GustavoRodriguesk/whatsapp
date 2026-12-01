<?php

declare(strict_types=1);

namespace App\Services;

use App\Config\Config;
use App\Repositories\TokenRepository;
use App\Repositories\UserRepository;
use App\Support\HttpException;

final class AuthService
{
    public function __construct(
        private readonly UserRepository $users,
        private readonly TokenRepository $tokens
    ) {
    }

    /** @param array<string, mixed> $input
     *  @return array{user: array<string, mixed>, token: string} */
    public function register(array $input): array
    {
        $name = trim((string) ($input['name'] ?? ''));
        $rawPhone = trim((string) ($input['phone'] ?? ''));
        $email = strtolower(trim((string) ($input['email'] ?? '')));
        $password = (string) ($input['password'] ?? '');
        $profilePhoto = isset($input['profile_photo']) && trim((string) $input['profile_photo']) !== ''
            ? trim((string) $input['profile_photo'])
            : null;
        $deviceName = isset($input['device_name']) ? trim((string) $input['device_name']) : null;

        $errors = [];
        if (mb_strlen($name) < 2 || mb_strlen($name) > 120) {
            $errors['name'] = 'Nome deve ter entre 2 e 120 caracteres.';
        }

        $phone = self::normalizePhone($rawPhone);
        $digits = preg_replace('/\D+/', '', $phone) ?? '';
        if (strlen($digits) < 8 || strlen($digits) > 15) {
            $errors['phone'] = 'Telefone invalido. Informe DDD e numero (8 a 15 digitos).';
        }

        if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false || mb_strlen($email) > 190) {
            $errors['email'] = 'E-mail invalido.';
        }

        if (mb_strlen($password) < 6) {
            $errors['password'] = 'A senha deve ter no minimo 6 caracteres.';
        }

        if ($profilePhoto !== null && mb_strlen($profilePhoto) > 500) {
            $errors['profile_photo'] = 'URL da foto de perfil excede 500 caracteres.';
        }

        if ($errors !== []) {
            throw new HttpException(422, 'Dados de cadastro invalidos.', $errors);
        }

        if ($this->users->existsByEmail($email)) {
            throw new HttpException(409, 'Ja existe uma conta cadastrada com este e-mail.');
        }

        if ($this->users->existsByPhone($phone)) {
            throw new HttpException(409, 'Ja existe uma conta cadastrada com este telefone.');
        }

        $passwordHash = password_hash($password, PASSWORD_DEFAULT);
        $user = $this->users->create($name, $phone, $email, $passwordHash, $profilePhoto);
        $token = $this->issueToken((int) $user['id'], $deviceName);

        return [
            'user'  => $user,
            'token' => $token,
        ];
    }

    /** @param array<string, mixed> $input
     *  @return array{user: array<string, mixed>, token: string} */
    public function login(array $input): array
    {
        $identifier = trim((string) ($input['email'] ?? $input['identifier'] ?? $input['phone'] ?? ''));
        $password = (string) ($input['password'] ?? '');
        $deviceName = isset($input['device_name']) ? trim((string) $input['device_name']) : null;

        if ($identifier === '' || $password === '') {
            throw new HttpException(422, 'Informe e-mail (ou telefone) e senha.');
        }

        $row = null;
        if (str_contains($identifier, '@')) {
            $row = $this->users->findByEmailWithPassword(strtolower($identifier));
        } else {
            $normalizedPhone = self::normalizePhone($identifier);
            $row = $this->users->findByPhoneWithPassword($normalizedPhone);
        }

        if ($row === null || !password_verify($password, (string) $row['password'])) {
            throw new HttpException(401, 'Credenciais invalidas. Verifique seu e-mail/telefone e senha.');
        }

        $userId = (int) $row['id'];
        $this->tokens->purgeExpiredForUser($userId);
        $token = $this->issueToken($userId, $deviceName);

        return [
            'user'  => $this->users->formatUser($row),
            'token' => $token,
        ];
    }

    public function logout(string $plainToken): void
    {
        $tokenHash = hash('sha256', $plainToken);
        $this->tokens->deleteByTokenHash($tokenHash);
    }

    /** @return array<string, mixed>|null */
    public function authenticateToken(string $plainToken): ?array
    {
        $tokenHash = hash('sha256', $plainToken);
        $row = $this->tokens->findValidUserByTokenHash($tokenHash);
        return $row !== null ? $this->users->formatUser($row) : null;
    }

    /** @param array<string, mixed> $input
     *  @return array<string, mixed> */
    public function updateProfile(int $userId, array $input): array
    {
        $current = $this->users->findById($userId);
        if ($current === null) {
            throw new HttpException(404, 'Usuario nao encontrado.');
        }

        $name = array_key_exists('name', $input)
            ? trim((string) $input['name'])
            : (string) $current['name'];

        $phone = array_key_exists('phone', $input)
            ? self::normalizePhone((string) $input['phone'])
            : (string) $current['phone'];

        $profilePhoto = array_key_exists('profile_photo', $input)
            ? (trim((string) $input['profile_photo']) !== '' ? trim((string) $input['profile_photo']) : null)
            : $current['profile_photo'];

        $errors = [];
        if (mb_strlen($name) < 2 || mb_strlen($name) > 120) {
            $errors['name'] = 'Nome deve ter entre 2 e 120 caracteres.';
        }

        $digits = preg_replace('/\D+/', '', $phone) ?? '';
        if (strlen($digits) < 8 || strlen($digits) > 15) {
            $errors['phone'] = 'Telefone invalido.';
        }

        if ($profilePhoto !== null && mb_strlen($profilePhoto) > 500) {
            $errors['profile_photo'] = 'URL da foto de perfil excede 500 caracteres.';
        }

        if ($errors !== []) {
            throw new HttpException(422, 'Dados de perfil invalidos.', $errors);
        }

        if ($this->users->existsByPhone($phone, $userId)) {
            throw new HttpException(409, 'Este telefone ja esta em uso por outra conta.');
        }

        $updated = $this->users->updateProfile($userId, $name, $phone, $profilePhoto);
        return $updated ?? $current;
    }

    private function issueToken(int $userId, ?string $deviceName = null): string
    {
        $plainToken = bin2hex(random_bytes(32));
        $tokenHash = hash('sha256', $plainToken);
        $ttlDays = Config::tokenTtlDays();
        $expiresAt = (new \DateTimeImmutable('now', new \DateTimeZone('UTC')))
            ->modify("+{$ttlDays} days")
            ->format('Y-m-d H:i:s');

        $cleanDevice = $deviceName !== null && $deviceName !== '' ? mb_substr($deviceName, 0, 120) : null;
        $this->tokens->create($userId, $tokenHash, $expiresAt, $cleanDevice);

        return $plainToken;
    }

    public static function normalizePhone(string $raw): string
    {
        $trimmed = trim($raw);
        $hasPlus = str_starts_with($trimmed, '+');
        $digits = preg_replace('/\D+/', '', $trimmed) ?? '';
        return $hasPlus && $digits !== '' ? '+' . $digits : $digits;
    }
}
