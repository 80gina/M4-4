"""교착상태를 코드에서 피하는 방법 예시. 제공 앱의 코드가 아니라 같은 모양(A→B, B→A)을 만든 작은 예제다."""
import threading
import time

LOCKS = {"A": threading.Lock(), "B": threading.Lock()}


def worker(name, order, results):
    first, second = order
    with LOCKS[first]:
        time.sleep(0.1)
        # 영원히 멈추지 않도록 1초만 기다리고, 못 잡으면 교착상태로 판단한다
        if LOCKS[second].acquire(timeout=1):
            LOCKS[second].release()
            results[name] = "완료"
        else:
            results[name] = f"{first} 를 잡은 채 {second} 를 1초 동안 못 잡음"


def run(title, order1, order2):
    results = {}
    threads = [threading.Thread(target=worker, args=("Thread-1", order1, results)),
               threading.Thread(target=worker, args=("Thread-2", order2, results))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    print(title)
    for name in sorted(results):
        print(f"  {name}: {results[name]}")


if __name__ == "__main__":
    run("고치기 전: 서로 반대 순서 (A→B, B→A)", ("A", "B"), ("B", "A"))
    run("고친 뒤: 같은 순서 (A→B, A→B)", ("A", "B"), ("A", "B"))
