<?php

declare(strict_types=1);

namespace App\Services;

use App\Repositories\ConversationRepository;
use App\Repositories\MessageRepository;
use App\Repositories\UserRepository;
use App\Support\HttpException;

final class ConversationService
{
    public function __construct(
        private readonly ConversationRepository $conversations,
        private readonly UserRepository $users,
        private readonly MessageRepository $messages
    ) {
    }

    /** @return array<int, array<string, mixed>> */
    public function listForUser(int $userId): array
    {
        // Quando o usuario consulta suas conversas, mensagens pendentes para ele passam para 'delivered'
        $this->messages->markAllIncomingAsDeliveredForUser($userId);
        return $this->conversations->listForUser($userId);
    }

    /** @return array{conversation: array<string, mixed>, created: bool} */
    public function startOrGetDirect(int $currentUserId, int $otherUserId): array
    {
        if ($otherUserId <= 0) {
            throw new HttpException(422, 'ID do contato invalido.');
        }

        if ($otherUserId === $currentUserId) {
            throw new HttpException(422, 'Nao e possivel iniciar uma conversa consigo mesmo.');
        }

        $targetUser = $this->users->findById($otherUserId);
        if ($targetUser === null) {
            throw new HttpException(404, 'Contato nao encontrado.');
        }

        $result = $this->conversations->findOrCreateDirect($currentUserId, $otherUserId);
        $detail = $this->conversations->findDetailForUser($result['id'], $currentUserId);

        if ($detail === null) {
            throw new HttpException(500, 'Erro ao carregar os detalhes da conversa.');
        }

        return [
            'conversation' => $detail,
            'created'      => $result['created'],
        ];
    }

    public function assertParticipant(int $conversationId, int $userId): void
    {
        if ($conversationId <= 0) {
            throw new HttpException(422, 'conversation_id invalido.');
        }

        if (!$this->conversations->exists($conversationId)) {
            throw new HttpException(404, 'Conversa nao encontrada.');
        }

        if (!$this->conversations->isParticipant($conversationId, $userId)) {
            throw new HttpException(403, 'Acesso negado: voce nao participa desta conversa.');
        }
    }
}
