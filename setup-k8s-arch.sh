#!/bin/bash
# Exit immediately if a command exits with a non-zero status.
set -e

echo "--- [1/6] Starting Kubernetes Control-Plane Setup on Arch Linux ---"

# --- PREREQUISITES ---
echo "--- [2/6] Configuring System Prerequisites ---"
echo "-> Disabling swap..."
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

echo "-> Loading required kernel modules..."
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
sudo modprobe overlay
sudo modprobe br_netfilter

echo "-> Configuring sysctl for networking..."
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-ip6tables = 1
net.bridge.bridge-nf-call-iptables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system

# --- CONTAINER RUNTIME (containerd) ---
echo "--- [3/6] Installing and Configuring Containerd ---"
sudo pacman -S --noconfirm containerd
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml >/dev/null
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd
sudo systemctl enable containerd

# --- KUBERNETES COMPONENTS ---
echo "--- [4/6] Installing kubeadm, kubelet, and kubectl ---"
sudo pacman -S --noconfirm kubeadm kubectl kubelet
sudo systemctl enable --now kubelet

# --- CLUSTER INITIALIZATION ---
echo "--- [5/6] Initializing Kubernetes Cluster with kubeadm ---"
echo "-> Pulling required container images..."
sudo kubeadm config images pull

echo "-> Running kubeadm init..."
# The IP address for --apiserver-advertise-address might need to be changed
# depending on your network setup. You can find your IP with `ip a`.
# For this script, we'll let kubeadm auto-detect it.
sudo kubeadm init --pod-network-cidr=192.168.0.0/16

# --- FINAL INSTRUCTIONS ---
echo "--- [6/6] Setup Complete! IMPORTANT NEXT STEPS! ---"
echo ""
echo "The script has finished. To start using your cluster, you MUST run the following commands as your regular user:"
echo ""
echo "  mkdir -p \$HOME/.kube"
echo "  sudo cp -i /etc/kubernetes/admin.conf \$HOME/.kube/config"
echo "  sudo chown \$(id -u):\$(id -g) \$HOME/.kube/config"
echo ""
echo "After that, you must install a CNI network plugin. For Calico, run:"
echo "  kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.28.0/manifests/calico.yaml"
echo ""
echo "A 'kubeadm join' command was printed above. Save it to join worker nodes to the cluster."
echo ""
