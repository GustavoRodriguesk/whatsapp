<?php

declare(strict_types=1);

namespace App\Repositories;

use PDO;

final class UserRepository
{
    public function __construct(private readonly PDO $db)
    {
    }

    /** @return array<string, mixed>|null */
    public function findById(int $id): ?array
    {
        $stmt = $this->db->prepare(
            'SELECT id, name, phone, email, profile_photo, created_at, updated_at
             FROM users
             WHERE id = :id
             LIMIT 1'
        );
        $stmt->execute(['id' => $id]);
        $row = $stmt->fetch();
        return $row !== false ? $this->formatUser($row) : null;
    }

    /** @return array<string, mixed>|null */
    public function findByEmailWithPassword(string $email): ?array
    {
        $stmt = $this->db->prepare(
            'SELECT id, name, phone, email, password, profile_photo, created_at, updated_at
             FROM users
             WHERE email = :email
             LIMIT 1'
        );
        $stmt->execute(['email' => $email]);
        $row = $stmt->fetch();
        return $row !== false ? $row : null;
    }

    /** @return array<string, mixed>|null */
    public function findByPhoneWithPassword(string $phone): ?array
    {
        $stmt = $this->db->prepare(
            'SELECT id, name, phone, email, password, profile_photo, created_at, updated_at
             FROM users
             WHERE phone = :phone
             LIMIT 1'
        );
        $stmt->execute(['phone' => $phone]);
        $row = $stmt->fetch();
        return $row !== false ? $row : null;
    }

    public function existsByEmail(string $email, ?int $excludeUserId = null): bool
    {
        if ($excludeUserId !== null) {
            $stmt = $this->db->prepare('SELECT 1 FROM users WHERE email = :email AND id <> :id LIMIT 1');
            $stmt->execute(['email' => $email, 'id' => $excludeUserId]);
        } else {
            $stmt = $this->db->prepare('SELECT 1 FROM users WHERE email = :email LIMIT 1');
            $stmt->execute(['email' => $email]);
        }
        return $stmt->fetchColumn() !== false;
    }

    public function existsByPhone(string $phone, ?int $excludeUserId = null): bool
    {
        if ($excludeUserId !== null) {
            $stmt = $this->db->prepare('SELECT 1 FROM users WHERE phone = :phone AND id <> :id LIMIT 1');
            $stmt->execute(['phone' => $phone, 'id' => $excludeUserId]);
        } else {
            $stmt = $this->db->prepare('SELECT 1 FROM users WHERE phone = :phone LIMIT 1');
            $stmt->execute(['phone' => $phone]);
        }
        return $stmt->fetchColumn() !== false;
    }

    /** @return array<string, mixed> */
    public function create(string $name, string $phone, string $email, string $passwordHash, ?string $profilePhoto = null): array
    {
        $stmt = $this->db->prepare(
            'INSERT INTO users (name, phone, email, password, profile_photo)
             VALUES (:name, :phone, :email, :password, :profile_photo)'
        );
        $stmt->execute([
            'name'          => $name,
            'phone'         => $phone,
            'email'         => $email,
            'password'      => $passwordHash,
            'profile_photo' => $profilePhoto,
        ]);

        $id = (int) $this->db->lastInsertId();
        return $this->findById($id) ?? [];
    }

    /** @return array<string, mixed>|null */
    public function updateProfile(int $userId, string $name, string $phone, ?string $profilePhoto): ?array
    {
        $stmt = $this->db->prepare(
            'UPDATE users
             SET name = :name, phone = :phone, profile_photo = :profile_photo, updated_at = CURRENT_TIMESTAMP
             WHERE id = :id'
        );
        $stmt->execute([
            'name'          => $name,
            'phone'         => $phone,
            'profile_photo' => $profilePhoto,
            'id'            => $userId,
        ]);

        return $this->findById($userId);
    }

    /** @return array<int, array<string, mixed>> */
    public function listExcept(int $excludeUserId, int $limit = 100): array
    {
        $stmt = $this->db->prepare(
            'SELECT id, name, phone, email, profile_photo, created_at, updated_at
             FROM users
             WHERE id <> :exclude_id
             ORDER BY name ASC
             LIMIT :lim'
        );
        $stmt->bindValue(':exclude_id', $excludeUserId, PDO::PARAM_INT);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();

        return array_map($this->formatUser(...), $stmt->fetchAll());
    }

    /** @return array<int, array<string, mixed>> */
    public function searchExcept(int $excludeUserId, string $query, int $limit = 50): array
    {
        $escaped = str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $query);
        $like = '%' . $escaped . '%';
        $digitsOnly = preg_replace('/\D+/', '', $query) ?? '';
        $phoneLike = $digitsOnly !== '' ? '%' . $digitsOnly . '%' : $like;

        $stmt = $this->db->prepare(
            'SELECT id, name, phone, email, profile_photo, created_at, updated_at
             FROM users
             WHERE id <> :exclude_id
               AND (name LIKE :name_q OR phone LIKE :phone_q)
             ORDER BY name ASC
             LIMIT :lim'
        );
        $stmt->bindValue(':exclude_id', $excludeUserId, PDO::PARAM_INT);
        $stmt->bindValue(':name_q', $like, PDO::PARAM_STR);
        $stmt->bindValue(':phone_q', $phoneLike, PDO::PARAM_STR);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();

        return array_map($this->formatUser(...), $stmt->fetchAll());
    }

    /** @param array<string, mixed> $row
     *  @return array<string, mixed> */
    public function formatUser(array $row): array
    {
        return [
            'id'            => (int) $row['id'],
            'name'          => (string) $row['name'],
            'phone'         => (string) $row['phone'],
            'email'         => (string) $row['email'],
            'profile_photo' => $row['profile_photo'] !== null ? (string) $row['profile_photo'] : null,
            'created_at'    => self::toIsoUtc((string) $row['created_at']),
            'updated_at'    => self::toIsoUtc((string) $row['updated_at']),
        ];
    }

    public static function toIsoUtc(string $mysqlDatetime): string
    {
        $dt = \DateTimeImmutable::createFromFormat('Y-m-d H:i:s', $mysqlDatetime, new \DateTimeZone('UTC'));
        if ($dt === false) {
            return $mysqlDatetime;
        }
        return $dt->format('Y-m-d\TH:i:s\Z');
    }
}
