<?php

declare(strict_types=1);

namespace App\Controllers;

use App\Services\ConversationService;
use App\Support\Request;
use App\Support\Response;

final class ConversationController
{
    public function __construct(private readonly ConversationService $conversationService)
    {
    }

    public function index(Request $request): never
    {
        $conversations = $this->conversationService->listForUser($request->userId());
        Response::success(['conversations' => $conversations]);
    }

    public function store(Request $request): never
    {
        $body = $request->body();
        $otherUserId = (int) ($body['participant_id'] ?? $body['user_id'] ?? 0);

        $result = $this->conversationService->startOrGetDirect($request->userId(), $otherUserId);
        $status = $result['created'] ? 201 : 200;
        $message = $result['created'] ? 'Conversa iniciada.' : 'Conversa existente recuperada.';

        Response::success([
            'conversation' => $result['conversation'],
            'created'      => $result['created'],
        ], $message, $status);
    }
}
