<?php

declare(strict_types=1);

namespace App\Repositories;

use PDO;

final class MessageRepository
{
    public function __construct(private readonly PDO $db)
    {
    }

    /** @return array<string, mixed> */
    public function create(int $conversationId, int $senderId, string $message, string $messageType = 'text'): array
    {
        $stmt = $this->db->prepare(
            'INSERT INTO messages (conversation_id, sender_id, message, message_type, status)
             VALUES (:conversation_id, :sender_id, :message, :message_type, :status)'
        );
        $stmt->execute([
            'conversation_id' => $conversationId,
            'sender_id'       => $senderId,
            'message'         => $message,
            'message_type'    => $messageType,
            'status'          => 'sent',
        ]);

        $id = (int) $this->db->lastInsertId();
        return $this->findById($id) ?? [];
    }

    /** @return array<string, mixed>|null */
    public function findById(int $id): ?array
    {
        $stmt = $this->db->prepare(
            'SELECT m.id, m.conversation_id, m.sender_id, m.message, m.message_type, m.status, m.created_at, m.updated_at,
                    u.name AS sender_name
             FROM messages m
             INNER JOIN users u ON u.id = m.sender_id
             WHERE m.id = :id
             LIMIT 1'
        );
        $stmt->execute(['id' => $id]);
        $row = $stmt->fetch();
        return $row !== false ? $this->formatMessage($row) : null;
    }

    /** @return array<int, array<string, mixed>> */
    public function listByConversation(int $conversationId, int $limit = 100, ?int $beforeId = null): array
    {
        if ($beforeId !== null && $beforeId > 0) {
            $stmt = $this->db->prepare(
                'SELECT * FROM (
                    SELECT m.id, m.conversation_id, m.sender_id, m.message, m.message_type, m.status, m.created_at, m.updated_at,
                           u.name AS sender_name
                    FROM messages m
                    INNER JOIN users u ON u.id = m.sender_id
                    WHERE m.conversation_id = :conv_id AND m.id < :before_id
                    ORDER BY m.id DESC
                    LIMIT :lim
                ) sub ORDER BY sub.id ASC'
            );
            $stmt->bindValue(':conv_id', $conversationId, PDO::PARAM_INT);
            $stmt->bindValue(':before_id', $beforeId, PDO::PARAM_INT);
            $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        } else {
            $stmt = $this->db->prepare(
                'SELECT * FROM (
                    SELECT m.id, m.conversation_id, m.sender_id, m.message, m.message_type, m.status, m.created_at, m.updated_at,
                           u.name AS sender_name
                    FROM messages m
                    INNER JOIN users u ON u.id = m.sender_id
                    WHERE m.conversation_id = :conv_id
                    ORDER BY m.id DESC
                    LIMIT :lim
                ) sub ORDER BY sub.id ASC'
            );
            $stmt->bindValue(':conv_id', $conversationId, PDO::PARAM_INT);
            $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        }

        $stmt->execute();
        return array_map($this->formatMessage(...), $stmt->fetchAll());
    }

    /** @return array<int, array<string, mixed>> */
    public function listNewInConversation(int $conversationId, int $afterId, int $limit = 200): array
    {
        $stmt = $this->db->prepare(
            'SELECT m.id, m.conversation_id, m.sender_id, m.message, m.message_type, m.status, m.created_at, m.updated_at,
                    u.name AS sender_name
             FROM messages m
             INNER JOIN users u ON u.id = m.sender_id
             WHERE m.conversation_id = :conv_id AND m.id > :after_id
             ORDER BY m.id ASC
             LIMIT :lim'
        );
        $stmt->bindValue(':conv_id', $conversationId, PDO::PARAM_INT);
        $stmt->bindValue(':after_id', $afterId, PDO::PARAM_INT);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();

        return array_map($this->formatMessage(...), $stmt->fetchAll());
    }

    /** @return array<int, array<string, mixed>> */
    public function listNewForUser(int $userId, int $afterId, int $limit = 200): array
    {
        $stmt = $this->db->prepare(
            'SELECT m.id, m.conversation_id, m.sender_id, m.message, m.message_type, m.status, m.created_at, m.updated_at,
                    u.name AS sender_name
             FROM messages m
             INNER JOIN conversation_participants cp
                ON cp.conversation_id = m.conversation_id AND cp.user_id = :user_id
             INNER JOIN users u ON u.id = m.sender_id
             WHERE m.id > :after_id
             ORDER BY m.id ASC
             LIMIT :lim'
        );
        $stmt->bindValue(':user_id', $userId, PDO::PARAM_INT);
        $stmt->bindValue(':after_id', $afterId, PDO::PARAM_INT);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();

        return array_map($this->formatMessage(...), $stmt->fetchAll());
    }

    /** Marca como entregues as mensagens enviadas por outros participantes que ainda estao com status 'sent' */
    public function markIncomingAsDeliveredInConversation(int $conversationId, int $recipientUserId): int
    {
        $stmt = $this->db->prepare(
            "UPDATE messages
             SET status = 'delivered', updated_at = CURRENT_TIMESTAMP
             WHERE conversation_id = :conv_id
               AND sender_id <> :recipient_id
               AND status = 'sent'"
        );
        $stmt->execute([
            'conv_id'      => $conversationId,
            'recipient_id' => $recipientUserId,
        ]);
        return $stmt->rowCount();
    }

    /** Marca como entregues todas as mensagens recebidas pelo usuario em qualquer conversa */
    public function markAllIncomingAsDeliveredForUser(int $recipientUserId): int
    {
        $stmt = $this->db->prepare(
            "UPDATE messages m
             INNER JOIN conversation_participants cp
                ON cp.conversation_id = m.conversation_id AND cp.user_id = :recipient_a
             SET m.status = 'delivered', m.updated_at = CURRENT_TIMESTAMP
             WHERE m.sender_id <> :recipient_b
               AND m.status = 'sent'"
        );
        $stmt->execute([
            'recipient_a' => $recipientUserId,
            'recipient_b' => $recipientUserId,
        ]);
        return $stmt->rowCount();
    }

    /** @return array<int, int> IDs das mensagens marcadas como lidas */
    public function markConversationAsRead(int $conversationId, int $readerUserId, ?int $upToMessageId = null): array
    {
        $sql = 'SELECT m.id
                FROM messages m
                LEFT JOIN message_reads mr
                    ON mr.message_id = m.id AND mr.user_id = :reader_a
                WHERE m.conversation_id = :conv_id
                  AND m.sender_id <> :reader_b
                  AND mr.id IS NULL';

        $params = [
            'reader_a' => $readerUserId,
            'conv_id'  => $conversationId,
            'reader_b' => $readerUserId,
        ];

        if ($upToMessageId !== null && $upToMessageId > 0) {
            $sql .= ' AND m.id <= :up_to_id';
            $params['up_to_id'] = $upToMessageId;
        }

        $stmt = $this->db->prepare($sql);
        $stmt->execute($params);
        $ids = array_map(static fn ($v): int => (int) $v, $stmt->fetchAll(PDO::FETCH_COLUMN));

        if ($ids === []) {
            return [];
        }

        $this->db->beginTransaction();
        try {
            $insertRead = $this->db->prepare(
                'INSERT IGNORE INTO message_reads (message_id, user_id) VALUES (:msg_id, :user_id)'
            );
            foreach ($ids as $msgId) {
                $insertRead->execute([
                    'msg_id'  => $msgId,
                    'user_id' => $readerUserId,
                ]);
            }

            $placeholders = implode(',', array_fill(0, count($ids), '?'));
            $updateStatus = $this->db->prepare(
                "UPDATE messages SET status = 'read', updated_at = CURRENT_TIMESTAMP WHERE id IN ({$placeholders})"
            );
            $updateStatus->execute($ids);

            $this->db->commit();
        } catch (\Throwable $e) {
            if ($this->db->inTransaction()) {
                $this->db->rollBack();
            }
            throw $e;
        }

        return $ids;
    }

    /** Retorna status atualizado das ultimas mensagens enviadas pelo usuario na conversa */
    /** @return array<int, array{id: int, status: string}> */
    public function getSentStatusUpdates(int $conversationId, int $senderUserId, int $limit = 100): array
    {
        $stmt = $this->db->prepare(
            'SELECT id, status
             FROM messages
             WHERE conversation_id = :conv_id AND sender_id = :sender_id
             ORDER BY id DESC
             LIMIT :lim'
        );
        $stmt->bindValue(':conv_id', $conversationId, PDO::PARAM_INT);
        $stmt->bindValue(':sender_id', $senderUserId, PDO::PARAM_INT);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();

        return array_map(
            static fn (array $row): array => [
                'id'     => (int) $row['id'],
                'status' => (string) $row['status'],
            ],
            $stmt->fetchAll()
        );
    }

    /** @param array<string, mixed> $row
     *  @return array<string, mixed> */
    private function formatMessage(array $row): array
    {
        return [
            'id'              => (int) $row['id'],
            'conversation_id' => (int) $row['conversation_id'],
            'sender_id'       => (int) $row['sender_id'],
            'sender_name'     => isset($row['sender_name']) ? (string) $row['sender_name'] : null,
            'message'         => (string) $row['message'],
            'message_type'    => (string) $row['message_type'],
            'status'          => (string) $row['status'],
            'created_at'      => UserRepository::toIsoUtc((string) $row['created_at']),
            'updated_at'      => UserRepository::toIsoUtc((string) $row['updated_at']),
        ];
    }
}
