"""메모리 누수를 코드에서 고치는 방법 예시. 제공 앱의 코드가 아니라 같은 증상을 흉내 낸 작은 예제다."""
import tracemalloc
from collections import deque

CHUNK = 1024 * 1024  # 1MB


def leaky(cache, i):
    cache.append(bytearray(CHUNK))  # 지우지 않고 계속 쌓는다


def measure(cache, rounds=100):
    tracemalloc.start()
    for i in range(1, rounds + 1):
        leaky(cache, i)
        if i % 25 == 0:
            now, _ = tracemalloc.get_traced_memory()
            print(f"  {i:3d}회: {now / CHUNK:6.1f}MB")
    tracemalloc.stop()


if __name__ == "__main__":
    print("고치기 전: list 에 계속 추가")
    measure([])
    print("고친 뒤: 최근 20개만 남기는 deque(maxlen=20)")
    measure(deque(maxlen=20))
