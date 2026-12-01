<?php

declare(strict_types=1);

namespace App\Repositories;

use PDO;

final class TokenRepository
{
    public function __construct(private readonly PDO $db)
    {
    }

    public function create(int $userId, string $tokenHash, string $expiresAtUtc, ?string $deviceName = null): void
    {
        $stmt = $this->db->prepare(
            'INSERT INTO user_tokens (user_id, token_hash, device_name, expires_at, last_used_at)
             VALUES (:user_id, :token_hash, :device_name, :expires_at, CURRENT_TIMESTAMP)'
        );
        $stmt->execute([
            'user_id'     => $userId,
            'token_hash'  => $tokenHash,
            'device_name' => $deviceName,
            'expires_at'  => $expiresAtUtc,
        ]);
    }

    /** @return array<string, mixed>|null */
    public function findValidUserByTokenHash(string $tokenHash): ?array
    {
        $stmt = $this->db->prepare(
            'SELECT u.id, u.name, u.phone, u.email, u.profile_photo, u.created_at, u.updated_at, t.id AS token_id
             FROM user_tokens t
             INNER JOIN users u ON u.id = t.user_id
             WHERE t.token_hash = :token_hash
               AND (t.expires_at IS NULL OR t.expires_at > UTC_TIMESTAMP())
             LIMIT 1'
        );
        $stmt->execute(['token_hash' => $tokenHash]);
        $row = $stmt->fetch();

        if ($row === false) {
            return null;
        }

        $touch = $this->db->prepare('UPDATE user_tokens SET last_used_at = CURRENT_TIMESTAMP WHERE id = :id');
        $touch->execute(['id' => (int) $row['token_id']]);

        unset($row['token_id']);
        return $row;
    }

    public function deleteByTokenHash(string $tokenHash): void
    {
        $stmt = $this->db->prepare('DELETE FROM user_tokens WHERE token_hash = :token_hash');
        $stmt->execute(['token_hash' => $tokenHash]);
    }

    public function purgeExpiredForUser(int $userId): void
    {
        $stmt = $this->db->prepare(
            'DELETE FROM user_tokens WHERE user_id = :user_id AND expires_at IS NOT NULL AND expires_at <= UTC_TIMESTAMP()'
        );
        $stmt->execute(['user_id' => $userId]);
    }
}
