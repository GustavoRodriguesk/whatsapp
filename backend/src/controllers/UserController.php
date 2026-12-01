<?php

declare(strict_types=1);

namespace App\Controllers;

use App\Repositories\UserRepository;
use App\Services\AuthService;
use App\Support\Request;
use App\Support\Response;

final class UserController
{
    public function __construct(
        private readonly UserRepository $users,
        private readonly AuthService $authService
    ) {
    }

    public function index(Request $request): never
    {
        $limit = max(1, min($request->queryInt('limit', 100) ?? 100, 200));
        $list = $this->users->listExcept($request->userId(), $limit);
        Response::success(['users' => $list]);
    }

    public function search(Request $request): never
    {
        $q = (string) ($request->query('q', '') ?? '');
        $limit = max(1, min($request->queryInt('limit', 50) ?? 50, 100));

        if ($q === '') {
            $list = $this->users->listExcept($request->userId(), $limit);
        } else {
            $list = $this->users->searchExcept($request->userId(), $q, $limit);
        }

        Response::success(['users' => $list]);
    }

    public function updateProfile(Request $request): never
    {
        $updated = $this->authService->updateProfile($request->userId(), $request->body());
        Response::success(['user' => $updated], 'Perfil atualizado com sucesso.');
    }
}
