<?php

declare(strict_types=1);

namespace App\Services;

use App\Repositories\ConversationRepository;
use App\Repositories\MessageRepository;
use App\Support\HttpException;

final class MessageService
{
    private const ALLOWED_TYPES = ['text', 'image', 'audio', 'file'];

    public function __construct(
        private readonly MessageRepository $messages,
        private readonly ConversationRepository $conversations,
        private readonly ConversationService $conversationService
    ) {
    }

    /** @return array<int, array<string, mixed>> */
    public function listMessages(int $conversationId, int $userId, int $limit = 100, ?int $beforeId = null): array
    {
        $this->conversationService->assertParticipant($conversationId, $userId);
        $safeLimit = max(1, min($limit, 200));

        $this->messages->markIncomingAsDeliveredInConversation($conversationId, $userId);
        return $this->messages->listByConversation($conversationId, $safeLimit, $beforeId);
    }

    /** @param array<string, mixed> $input
     *  @return array<string, mixed> */
    public function sendMessage(int $userId, array $input): array
    {
        $conversationId = isset($input['conversation_id']) ? (int) $input['conversation_id'] : 0;
        $text = trim((string) ($input['message'] ?? ''));
        $type = strtolower(trim((string) ($input['message_type'] ?? 'text')));

        $this->conversationService->assertParticipant($conversationId, $userId);

        if ($text === '') {
            throw new HttpException(422, 'A mensagem nao pode estar vazia.');
        }

        if (mb_strlen($text) > 5000) {
            throw new HttpException(422, 'A mensagem excede o limite de 5000 caracteres.');
        }

        if (!in_array($type, self::ALLOWED_TYPES, true)) {
            throw new HttpException(422, 'Tipo de mensagem invalido.');
        }

        $created = $this->messages->create($conversationId, $userId, $text, $type);
        $this->conversations->touch($conversationId);

        return $created;
    }

    /** @param array<string, mixed> $input
     *  @return array{conversation_id: int, updated_count: int, read_message_ids: array<int, int>} */
    public function markAsRead(int $userId, array $input): array
    {
        $conversationId = isset($input['conversation_id']) ? (int) $input['conversation_id'] : 0;
        $upToId = isset($input['up_to_id']) ? (int) $input['up_to_id'] : (isset($input['message_id']) ? (int) $input['message_id'] : null);

        $this->conversationService->assertParticipant($conversationId, $userId);

        $ids = $this->messages->markConversationAsRead($conversationId, $userId, $upToId);

        return [
            'conversation_id'  => $conversationId,
            'updated_count'    => count($ids),
            'read_message_ids' => $ids,
        ];
    }

    /** @return array<string, mixed> */
    public function sync(int $userId, ?int $conversationId, int $afterId): array
    {
        $safeAfterId = max(0, $afterId);

        if ($conversationId !== null && $conversationId > 0) {
            $this->conversationService->assertParticipant($conversationId, $userId);

            // Marca mensagens recebidas na conversa como entregues
            $this->messages->markIncomingAsDeliveredInConversation($conversationId, $userId);

            $newMessages = $this->messages->listNewInConversation($conversationId, $safeAfterId);
            $statusUpdates = $this->messages->getSentStatusUpdates($conversationId, $userId);

            $latestId = $safeAfterId;
            foreach ($newMessages as $msg) {
                if ((int) $msg['id'] > $latestId) {
                    $latestId = (int) $msg['id'];
                }
            }

            return [
                'conversation_id'   => $conversationId,
                'after_id'          => $safeAfterId,
                'latest_message_id' => $latestId,
                'messages'          => $newMessages,
                'status_updates'    => $statusUpdates,
            ];
        }

        // Sync global para tela de lista de conversas
        $this->messages->markAllIncomingAsDeliveredForUser($userId);
        $newMessages = $this->messages->listNewForUser($userId, $safeAfterId);
        $conversations = $this->conversations->listForUser($userId);

        $latestId = $safeAfterId;
        foreach ($newMessages as $msg) {
            if ((int) $msg['id'] > $latestId) {
                $latestId = (int) $msg['id'];
            }
        }

        return [
            'after_id'          => $safeAfterId,
            'latest_message_id' => $latestId,
            'messages'          => $newMessages,
            'conversations'     => $conversations,
        ];
    }
}
