<?php

declare(strict_types=1);

namespace App\Controllers;

use App\Services\AuthService;
use App\Support\Request;
use App\Support\Response;

final class AuthController
{
    public function __construct(private readonly AuthService $authService)
    {
    }

    public function register(Request $request): never
    {
        $result = $this->authService->register($request->body());
        Response::success($result, 'Conta criada com sucesso.', 201);
    }

    public function login(Request $request): never
    {
        $result = $this->authService->login($request->body());
        Response::success($result, 'Login realizado com sucesso.');
    }

    public function logout(Request $request): never
    {
        $token = $request->bearerToken();
        if ($token !== null) {
            $this->authService->logout($token);
        }
        Response::success(null, 'Logout realizado com sucesso.');
    }

    public function me(Request $request): never
    {
        Response::success([
            'user' => $request->user(),
        ]);
    }
}
