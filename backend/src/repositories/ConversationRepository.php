<?php

declare(strict_types=1);

namespace App\Repositories;

use PDO;

final class ConversationRepository
{
    public function __construct(private readonly PDO $db)
    {
    }

    public function isParticipant(int $conversationId, int $userId): bool
    {
        $stmt = $this->db->prepare(
            'SELECT 1
             FROM conversation_participants
             WHERE conversation_id = :conv_id AND user_id = :user_id
             LIMIT 1'
        );
        $stmt->execute([
            'conv_id' => $conversationId,
            'user_id' => $userId,
        ]);
        return $stmt->fetchColumn() !== false;
    }

    public function exists(int $conversationId): bool
    {
        $stmt = $this->db->prepare('SELECT 1 FROM conversations WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $conversationId]);
        return $stmt->fetchColumn() !== false;
    }

    public static function buildDirectKey(int $userA, int $userB): string
    {
        $min = min($userA, $userB);
        $max = max($userA, $userB);
        return "direct:{$min}:{$max}";
    }

    public function findByDirectKey(string $directKey): ?int
    {
        $stmt = $this->db->prepare('SELECT id FROM conversations WHERE direct_key = :dk LIMIT 1');
        $stmt->execute(['dk' => $directKey]);
        $val = $stmt->fetchColumn();
        return $val !== false ? (int) $val : null;
    }

    /** @return array{id: int, created: bool} */
    public function findOrCreateDirect(int $userA, int $userB): array
    {
        $directKey = self::buildDirectKey($userA, $userB);
        $existingId = $this->findByDirectKey($directKey);
        if ($existingId !== null) {
            return ['id' => $existingId, 'created' => false];
        }

        $this->db->beginTransaction();
        try {
            // Re-verifica dentro da transacao para evitar race conditions
            $existingId = $this->findByDirectKey($directKey);
            if ($existingId !== null) {
                $this->db->commit();
                return ['id' => $existingId, 'created' => false];
            }

            $stmt = $this->db->prepare('INSERT INTO conversations (direct_key) VALUES (:dk)');
            $stmt->execute(['dk' => $directKey]);
            $convId = (int) $this->db->lastInsertId();

            $partStmt = $this->db->prepare(
                'INSERT INTO conversation_participants (conversation_id, user_id) VALUES (:cid, :uid)'
            );
            $partStmt->execute(['cid' => $convId, 'uid' => $userA]);
            $partStmt->execute(['cid' => $convId, 'uid' => $userB]);

            $this->db->commit();
            return ['id' => $convId, 'created' => true];
        } catch (\Throwable $e) {
            if ($this->db->inTransaction()) {
                $this->db->rollBack();
            }
            // Caso tenha ocorrido chave duplicada concorrente, retorna a existente
            $existingId = $this->findByDirectKey($directKey);
            if ($existingId !== null) {
                return ['id' => $existingId, 'created' => false];
            }
            throw $e;
        }
    }

    /** @return array<int, array<string, mixed>> */
    public function listForUser(int $userId): array
    {
        $sql = <<<'SQL'
SELECT
    c.id,
    c.created_at,
    c.updated_at,
    other.id AS other_id,
    other.name AS other_name,
    other.phone AS other_phone,
    other.email AS other_email,
    other.profile_photo AS other_profile_photo,
    last_msg.id AS last_message_id,
    last_msg.sender_id AS last_message_sender_id,
    last_msg.message AS last_message_text,
    last_msg.message_type AS last_message_type,
    last_msg.status AS last_message_status,
    last_msg.created_at AS last_message_created_at,
    (
        SELECT COUNT(*)
        FROM messages m_unread
        LEFT JOIN message_reads mr
          ON mr.message_id = m_unread.id AND mr.user_id = :uid_unread
        WHERE m_unread.conversation_id = c.id
          AND m_unread.sender_id <> :uid_sender
          AND mr.id IS NULL
    ) AS unread_count
FROM conversations c
INNER JOIN conversation_participants cp_self
    ON cp_self.conversation_id = c.id AND cp_self.user_id = :uid_self
INNER JOIN conversation_participants cp_other
    ON cp_other.conversation_id = c.id AND cp_other.user_id <> :uid_other
INNER JOIN users other
    ON other.id = cp_other.user_id
LEFT JOIN messages last_msg
    ON last_msg.id = (
        SELECT MAX(m2.id)
        FROM messages m2
        WHERE m2.conversation_id = c.id
    )
ORDER BY COALESCE(last_msg.created_at, c.updated_at) DESC, c.id DESC
SQL;

        $stmt = $this->db->prepare($sql);
        $stmt->execute([
            'uid_unread' => $userId,
            'uid_sender' => $userId,
            'uid_self'   => $userId,
            'uid_other'  => $userId,
        ]);

        return array_map($this->formatConversationRow(...), $stmt->fetchAll());
    }

    /** @return array<string, mixed>|null */
    public function findDetailForUser(int $conversationId, int $userId): ?array
    {
        $sql = <<<'SQL'
SELECT
    c.id,
    c.created_at,
    c.updated_at,
    other.id AS other_id,
    other.name AS other_name,
    other.phone AS other_phone,
    other.email AS other_email,
    other.profile_photo AS other_profile_photo,
    last_msg.id AS last_message_id,
    last_msg.sender_id AS last_message_sender_id,
    last_msg.message AS last_message_text,
    last_msg.message_type AS last_message_type,
    last_msg.status AS last_message_status,
    last_msg.created_at AS last_message_created_at,
    (
        SELECT COUNT(*)
        FROM messages m_unread
        LEFT JOIN message_reads mr
          ON mr.message_id = m_unread.id AND mr.user_id = :uid_unread
        WHERE m_unread.conversation_id = c.id
          AND m_unread.sender_id <> :uid_sender
          AND mr.id IS NULL
    ) AS unread_count
FROM conversations c
INNER JOIN conversation_participants cp_self
    ON cp_self.conversation_id = c.id AND cp_self.user_id = :uid_self
INNER JOIN conversation_participants cp_other
    ON cp_other.conversation_id = c.id AND cp_other.user_id <> :uid_other
INNER JOIN users other
    ON other.id = cp_other.user_id
LEFT JOIN messages last_msg
    ON last_msg.id = (
        SELECT MAX(m2.id)
        FROM messages m2
        WHERE m2.conversation_id = c.id
    )
WHERE c.id = :conv_id
LIMIT 1
SQL;

        $stmt = $this->db->prepare($sql);
        $stmt->execute([
            'uid_unread' => $userId,
            'uid_sender' => $userId,
            'uid_self'   => $userId,
            'uid_other'  => $userId,
            'conv_id'    => $conversationId,
        ]);

        $row = $stmt->fetch();
        return $row !== false ? $this->formatConversationRow($row) : null;
    }

    public function touch(int $conversationId): void
    {
        $stmt = $this->db->prepare('UPDATE conversations SET updated_at = CURRENT_TIMESTAMP WHERE id = :id');
        $stmt->execute(['id' => $conversationId]);
    }

    /** @param array<string, mixed> $row
     *  @return array<string, mixed> */
    private function formatConversationRow(array $row): array
    {
        $lastMessage = null;
        if ($row['last_message_id'] !== null) {
            $lastMessage = [
                'id'           => (int) $row['last_message_id'],
                'sender_id'    => (int) $row['last_message_sender_id'],
                'message'      => (string) $row['last_message_text'],
                'message_type' => (string) $row['last_message_type'],
                'status'       => (string) $row['last_message_status'],
                'created_at'   => UserRepository::toIsoUtc((string) $row['last_message_created_at']),
            ];
        }

        return [
            'id'           => (int) $row['id'],
            'created_at'   => UserRepository::toIsoUtc((string) $row['created_at']),
            'updated_at'   => UserRepository::toIsoUtc((string) $row['updated_at']),
            'unread_count' => (int) $row['unread_count'],
            'other_user'   => [
                'id'            => (int) $row['other_id'],
                'name'          => (string) $row['other_name'],
                'phone'         => (string) $row['other_phone'],
                'email'         => (string) $row['other_email'],
                'profile_photo' => $row['other_profile_photo'] !== null ? (string) $row['other_profile_photo'] : null,
            ],
            'last_message' => $lastMessage,
        ];
    }
}
