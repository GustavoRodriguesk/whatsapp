<?php

declare(strict_types=1);

namespace App\Middleware;

use App\Services\AuthService;
use App\Support\HttpException;
use App\Support\Request;

final class AuthMiddleware
{
    public function __construct(private readonly AuthService $authService)
    {
    }

    public function __invoke(Request $request): void
    {
        $token = $request->bearerToken();
        if ($token === null || $token === '') {
            throw new HttpException(401, 'Token de autenticacao nao informado.');
        }

        $user = $this->authService->authenticateToken($token);
        if ($user === null) {
            throw new HttpException(401, 'Sessao invalida ou expirada. Faca login novamente.');
        }

        $request->setUser($user, $token);
    }
}
