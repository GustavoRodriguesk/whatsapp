<?php

declare(strict_types=1);

namespace App\Support;

final class Router
{
    /** @var array<int, array{method: string, path: string, handler: callable, middlewares: array<int, callable>}> */
    private array $routes = [];

    /** @param array<int, callable> $middlewares */
    public function add(string $method, string $path, callable $handler, array $middlewares = []): void
    {
        $normalizedPath = rtrim($path, '/');
        if ($normalizedPath === '') {
            $normalizedPath = '/';
        }

        $this->routes[] = [
            'method'      => strtoupper($method),
            'path'        => $normalizedPath,
            'handler'     => $handler,
            'middlewares' => $middlewares,
        ];
    }

    public function dispatch(Request $request): void
    {
        $method = $request->method();
        $path = $request->path();

        $pathMatched = false;

        foreach ($this->routes as $route) {
            if ($route['path'] !== $path) {
                continue;
            }
            $pathMatched = true;

            if ($route['method'] !== $method) {
                continue;
            }

            foreach ($route['middlewares'] as $middleware) {
                $middleware($request);
            }

            ($route['handler'])($request);
            return;
        }

        if ($pathMatched) {
            throw new HttpException(405, 'Metodo HTTP nao permitido para esta rota.');
        }

        throw new HttpException(404, 'Rota nao encontrada.');
    }
}
