# DOLPHY Hello Python

def main():
    print("Hello from embedded Python on iOS")
    import sys
    print("Python:", sys.version.split()[0])
    print("Platform:", sys.platform)

main()
