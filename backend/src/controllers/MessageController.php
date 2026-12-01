<?php

declare(strict_types=1);

namespace App\Controllers;

use App\Services\MessageService;
use App\Support\Request;
use App\Support\Response;

final class MessageController
{
    public function __construct(private readonly MessageService $messageService)
    {
    }

    public function index(Request $request): never
    {
        $conversationId = $request->queryInt('conversation_id', 0) ?? 0;
        $limit = $request->queryInt('limit', 100) ?? 100;
        $beforeId = $request->queryInt('before_id');

        $messages = $this->messageService->listMessages(
            $conversationId,
            $request->userId(),
            $limit,
            $beforeId
        );

        Response::success([
            'conversation_id' => $conversationId,
            'messages'        => $messages,
        ]);
    }

    public function store(Request $request): never
    {
        $created = $this->messageService->sendMessage($request->userId(), $request->body());
        Response::success(['message' => $created], 'Mensagem enviada.', 201);
    }

    public function markRead(Request $request): never
    {
        $result = $this->messageService->markAsRead($request->userId(), $request->body());
        Response::success($result, 'Mensagens marcadas como lidas.');
    }

    public function sync(Request $request): never
    {
        $conversationId = $request->queryInt('conversation_id');
        $afterId = $request->queryInt('after_id', 0) ?? 0;

        $result = $this->messageService->sync($request->userId(), $conversationId, $afterId);
        Response::success($result);
    }
}
